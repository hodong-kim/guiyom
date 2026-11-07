-- ============================================================================
-- tests-scroll_area.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with GNAT.OS_Lib;
with Clair.Test.Assertions;
with Ada.Exceptions;
with Ada.Real_Time;
with Ada.Text_IO;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Session.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with Guiyom.Widget.Scroll_Area;
with Guiyom.Widget.Scroll_Area.Prepared;
with Guiyom.Widget.Scroll_Area.Tester;
with Guiyom.Widget.Scroll_Viewport;
with Guiyom.Widget.Scroll_Bar;
with Guiyom.Widget.Scroll_Bar.Tester;
with Guiyom.Events;
with Guiyom.Render_Commands;
with Guiyom.Widget.Scroll;
with Guiyom.Widget.Scroll.Prepared;
with Guiyom.Widget.Scroll.Tester;
with Guiyom.Widget.Tester;
with Guiyom.Theme;
with Interfaces;
with Guiyom.Widget;

package body Tests.Scroll_Area is

  procedure stop_failed_scroll_fixture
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
  end stop_failed_scroll_fixture;
  use type Guiyom.Coord;
  use type Guiyom.Rect;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Widget.Scroll.Snapshot;
  use type Guiyom.Widget.Scroll_Area.Scroll_Bar_Policy;
  use type Guiyom.Limit_Kind;

  type Probe is new Guiyom.Widget.Object with record
    requested_w : Guiyom.Extent := 120;
    requested_h : Guiyom.Extent := 200;
    wrap : Boolean := False;
    fail_measure : Boolean := False;
    finalization_count : access Natural := null;
  end record;

  overriding procedure on_finalize_owned_resources (self : in out Probe);

  type Probe_Access is access all Probe'class;

  overriding function on_measure
    (self : in out Probe; constraints : Guiyom.Measure_Constraints)
     return Guiyom.Measure_Result
  is
    width : Guiyom.Extent := self.requested_w;
    height : Guiyom.Extent := self.requested_h;
  begin
    if self.fail_measure then
      raise Constraint_Error with "injected content measure failure";
    end if;
    if constraints.horizontal.maximum.kind = Guiyom.Finite then
      if self.wrap and then constraints.horizontal.maximum.value < 110 then
        height := 230;
      end if;
      width := Guiyom.Extent'min(width, constraints.horizontal.maximum.value);
    end if;
    return (minimum => (0, 0), preferred => (width, height));
  end on_measure;

  overriding procedure on_finalize_owned_resources (self : in out Probe) is
  begin
    if self.finalization_count /= null then
      self.finalization_count.all := self.finalization_count.all + 1;
    end if;
    Guiyom.Widget.on_finalize_owned_resources (Guiyom.Widget.Object(self));
  end on_finalize_owned_resources;

  -- A valid responsive child may collapse content at a narrow breakpoint,
  -- so showing an automatic vertical bar can eliminate the very overflow
  -- that requested it. No candidate may be published in that case.
  type Candidate_Width_Array is array (Positive range 1 .. 4) of Guiyom.Extent;

  type Breakpoint_Probe is new Guiyom.Widget.Object with record
    unstable : Boolean := False;
    short_content : Boolean := False;
    bad_measure_calls : Natural := 0;
    candidate_widths : Candidate_Width_Array := [others => 0];
    arrange_calls : Natural := 0;
  end record;

  type Breakpoint_Probe_Access is access all Breakpoint_Probe'class;

  overriding function on_measure
    (self : in out Breakpoint_Probe;
     constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result;

  overriding procedure on_arrange
    (self : in out Breakpoint_Probe;
     allocated_rect : Guiyom.Rect);

  overriding function on_measure
    (self : in out Breakpoint_Probe;
     constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result
  is
    maximum : constant Guiyom.Extent_Limit :=
      constraints.horizontal.maximum;
    width : constant Guiyom.Extent :=
      (if maximum.kind = Guiyom.Finite then maximum.value else 100);
    height : Guiyom.Extent := 140;
  begin
    if self.unstable then
      if maximum.kind /= Guiyom.Finite then
        raise Program_Error with
          "Breakpoint fixture expected a finite horizontal constraint";
      end if;
      self.bad_measure_calls := self.bad_measure_calls + 1;
      if self.bad_measure_calls <= self.candidate_widths'Length then
        self.candidate_widths(self.bad_measure_calls) := width;
      end if;
      -- Width >= 90 uses the expanded panel; narrow widths collapse it.
      -- With an Auto vertical bar, both candidate choices contradict
      -- their own resulting overflow and must fail as a whole.
      height := (if width >= 90 then 140 else 24);
    elsif self.short_content then
      height := 24;
    end if;
    return
      (minimum => (width => 0, height => 0),
       preferred => (width => Guiyom.Extent'min(80, width),
                     height => height));
  end on_measure;

  overriding procedure on_arrange
    (self : in out Breakpoint_Probe;
     allocated_rect : Guiyom.Rect)
  is
    pragma unreferenced (allocated_rect);
  begin
    self.arrange_calls := self.arrange_calls + 1;
  end on_arrange;

  procedure test_automatic (reporter : in out Clair.Test.Reporter.Context) is
    area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
      Guiyom.Widget.Scroll_Area.create;
    owner : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(area);
    child : constant Probe_Access := new Probe;
  begin
    area.set_content (Guiyom.Widget.Widget_Access(child));
    area.measure
      ((horizontal => (0, Guiyom.finite_limit(100)),
        vertical => (0, Guiyom.finite_limit(100))));
    area.arrange ((0, 0, 100, 100));
    Clair.Test.Assertions.assert_true (reporter,
      child.get_geometry.width = 120 and child.get_geometry.height = 200,
      "Automatic scrollbars retain overflow content size.");
    Guiyom.Widget.destroy (owner);
  exception
    when others =>
      Guiyom.Widget.destroy (owner);
      raise;
  end test_automatic;

  procedure test_policies (reporter : in out Clair.Test.Reporter.Context) is
    type Pair is record
      w, h : Guiyom.Extent;
      h_policy, v_policy : Guiyom.Widget.Scroll_Area.Scroll_Bar_Policy :=
        Guiyom.Widget.Scroll_Area.Automatic;
      expected_h, expected_v : Boolean;
    end record;
    cases : constant array (Positive range <>) of Pair :=
      [(30, 30,  Guiyom.Widget.Scroll_Area.Automatic,
        Guiyom.Widget.Scroll_Area.Automatic, False, False),
       (200, 30, Guiyom.Widget.Scroll_Area.Automatic,
        Guiyom.Widget.Scroll_Area.Automatic, True, False),
       (30, 200, Guiyom.Widget.Scroll_Area.Automatic,
        Guiyom.Widget.Scroll_Area.Automatic, False, True),
       (200, 200, Guiyom.Widget.Scroll_Area.Automatic,
        Guiyom.Widget.Scroll_Area.Automatic, True, True),
       (95, 200, Guiyom.Widget.Scroll_Area.Automatic,
        Guiyom.Widget.Scroll_Area.Automatic, True, True),
       (30, 30, Guiyom.Widget.Scroll_Area.Always,
        Guiyom.Widget.Scroll_Area.Never, True, False)];
  begin
    for choice of cases loop
      declare
        area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
          Guiyom.Widget.Scroll_Area.create
            (horizontal_policy => choice.h_policy,
             vertical_policy => choice.v_policy);
        owner : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access (area);
        child : constant Probe_Access := new Probe;
        v : Guiyom.Widget.Widget_Access := null;
        hb : Guiyom.Widget.Widget_Access := null;
        vb : Guiyom.Widget.Widget_Access := null;
      begin
        child.requested_w := choice.w;
        child.requested_h := choice.h;
        area.set_content (Guiyom.Widget.Widget_Access(child));
        if choice.h_policy = Guiyom.Widget.Scroll_Area.Always then
          area.measure
            ((horizontal => (0, Guiyom.unbounded_limit),
              vertical => (0, Guiyom.unbounded_limit)));
          Clair.Test.Assertions.assert_true (reporter,
            area.get_measure_result.preferred.height > choice.h,
            "Always-visible horizontal bar contributes intrinsic height.");
        end if;
        area.measure
          ((horizontal => (0, Guiyom.finite_limit(100)),
            vertical => (0, Guiyom.finite_limit(100))));
        area.arrange ((0, 0, 100, 100));
        v := Guiyom.Widget.Tester.retain_child_for_test(area.all, 1);
        hb := Guiyom.Widget.Tester.retain_child_for_test(area.all, 2);
        vb := Guiyom.Widget.Tester.retain_child_for_test(area.all, 3);
        Clair.Test.Assertions.assert_true (reporter,
          hb.is_visible = choice.expected_h and then
          vb.is_visible = choice.expected_v,
          "Automatic and explicit scrollbar visibility matches overflow.");
        Clair.Test.Assertions.assert_true (reporter,
          v.get_geometry.width =
            (if vb.is_visible then 100 - vb.get_geometry.width else 100) and then
          v.get_geometry.height =
            (if hb.is_visible then 100 - hb.get_geometry.height else 100),
          "Both scrollbar allocations produce one coherent viewport extent.");
        area.set_scroll_bar_policies
          (Guiyom.Widget.Scroll_Area.Always,
           Guiyom.Widget.Scroll_Area.Always);
        area.arrange ((0, 0, 100, 100));
        Clair.Test.Assertions.assert_true (reporter,
          hb.is_visible and then vb.is_visible,
          "Policy replacement forces both scrollbar surfaces.");

        area.set_scroll_bar_policies
          (Guiyom.Widget.Scroll_Area.Never,
           Guiyom.Widget.Scroll_Area.Never);
        area.arrange ((0, 0, 100, 100));
        Clair.Test.Assertions.assert_true (reporter,
          not hb.is_visible and then not vb.is_visible and then
          v.get_geometry = (0, 0, 100, 100),
          "Hidden scrollbars restore the entire viewport allocation.");
        Guiyom.Widget.release_live (vb);
        Guiyom.Widget.release_live (hb);
        Guiyom.Widget.release_live (v);
        Guiyom.Widget.destroy (owner);
      exception
        when others =>
          if vb /= null then Guiyom.Widget.release_live (vb); end if;
          if hb /= null then Guiyom.Widget.release_live (hb); end if;
          if v /= null then Guiyom.Widget.release_live (v); end if;
          Guiyom.Widget.destroy (owner);
          raise;
      end;
    end loop;
  end test_policies;

  procedure test_single_child_and_failed_measure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
      Guiyom.Widget.Scroll_Area.create;
    owner : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(area);
    child : constant Probe_Access := new Probe;
    extra : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(new Probe);
    viewport : Guiyom.Widget.Widget_Access := null;
    rejected : Boolean := False;
    before : Guiyom.Widget.Scroll.Snapshot;
    after : Guiyom.Widget.Scroll.Snapshot;
  begin
    area.set_content (Guiyom.Widget.Widget_Access(child));
    viewport := Guiyom.Widget.Tester.retain_child_for_test (area.all, 1);
    begin
      viewport.add_child (extra);
    exception
      when Program_Error => rejected := True;
    end;
    Clair.Test.Assertions.assert_true (reporter,
      rejected and then
      Guiyom.Widget.Tester.child_count_for_test(viewport.all) = 1,
      "Viewport forbids a second child before ownership is disturbed.");
    Guiyom.Widget.destroy (extra);

    area.arrange ((0, 0, 100, 100));
    before := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access
      (viewport).get_vertical_scroll_context.get_snapshot;
    child.fail_measure := True;
    rejected := False;
    begin
      area.arrange ((0, 0, 70, 70));
    exception
      when Constraint_Error => rejected := True;
    end;
    after := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access
      (viewport).get_vertical_scroll_context.get_snapshot;
    Clair.Test.Assertions.assert_true (reporter,
      rejected and then before = after,
      "Candidate measurement failure cannot publish Scroll geometry.");
    Guiyom.Widget.release_live (viewport);
    viewport := null;
    Guiyom.Widget.destroy (owner);
  exception
    when others =>
      if viewport /= null then Guiyom.Widget.release_live (viewport); end if;
      if extra /= null then Guiyom.Widget.destroy (extra); end if;
      Guiyom.Widget.destroy (owner);
      raise;
  end test_single_child_and_failed_measure;

  procedure test_forced_and_repeated_lifetimes
    (reporter : in out Clair.Test.Reporter.Context)
  is
  begin
    for round in 1 .. 256 loop
      declare
        area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
          Guiyom.Widget.Scroll_Area.create
            (horizontal_axis => Guiyom.Widget.Scroll_Viewport.Constrained);
        owner : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(area);
        child : constant Probe_Access := new Probe;
        count : Natural := 0;
      begin
        child.wrap := True;
        child.requested_w := 95;
        child.requested_h := 105;
        area.set_content (Guiyom.Widget.Widget_Access(child));
        for size in Guiyom.Extent range 0 .. 3 loop
          area.measure
            ((horizontal => (0, Guiyom.finite_limit(size)),
              vertical => (0, Guiyom.finite_limit(size))));
          area.arrange ((0, 0, size, size));
          count := count + 1;
        end loop;
        area.arrange ((0, 0, 100, 100));
        count := count + 1;
        Clair.Test.Assertions.assert_true (reporter,
          count = 5 and then child.get_geometry.width = 84 and then
          child.get_geometry.height = 230,
          "Constrained width reflows once at final viewport width.");
        Guiyom.Widget.destroy (owner);
      exception
        when others =>
          Guiyom.Widget.destroy (owner);
          raise;
      end;
    end loop;
  end test_forced_and_repeated_lifetimes;

  procedure test_spacing_theme_and_short_content
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe;
    area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
      Guiyom.Widget.Scroll_Area.create
        (horizontal_policy => Guiyom.Widget.Scroll_Area.Never,
         vertical_policy => Guiyom.Widget.Scroll_Area.Automatic,
         horizontal_axis => Guiyom.Widget.Scroll_Viewport.Constrained,
         scroll_bar_spacing => 4);
    child : constant Probe_Access := new Probe;
    viewport : Guiyom.Widget.Widget_Access := null;
    horizontal_bar : Guiyom.Widget.Widget_Access := null;
    vertical_bar : Guiyom.Widget.Widget_Access := null;
    definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
  begin
    root.add_child (Guiyom.Widget.Widget_Access(area));
    area.set_content (Guiyom.Widget.Widget_Access(child));
    viewport := Guiyom.Widget.Tester.retain_child_for_test (area.all, 1);
    horizontal_bar := Guiyom.Widget.Tester.retain_child_for_test (area.all, 2);
    vertical_bar := Guiyom.Widget.Tester.retain_child_for_test (area.all, 3);

    for numerator in 2 .. 4 loop
      declare
        scale : constant Guiyom.Rational_Scale :=
          (Interfaces.Integer_64(numerator), 2);
        expected_thickness : Guiyom.Extent;
      begin
        definition.metrics.scroll_bar_extent :=
          (if numerator = 3 then 9 else 12);
        Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
        Guiyom.Widget.Tester.set_root_scales_for_test
          (root, (display_scale => scale,
                  text_scale_factor => (1, 1),
                  font_scale => scale));
        -- Display scale changes raster density, not logical bar thickness.
        expected_thickness := definition.metrics.scroll_bar_extent;

        for width in Guiyom.Extent range 0 .. 4 loop
          area.measure
            ((horizontal => (0, Guiyom.finite_limit(width)),
              vertical => (0, Guiyom.finite_limit(100))));
          area.arrange ((0, 0, width, 100));
          Clair.Test.Assertions.assert_true (reporter,
            vertical_bar.is_visible and then
            not horizontal_bar.is_visible and then
            viewport.get_geometry.width >= 0 and then
            vertical_bar.get_geometry.width =
              Guiyom.Extent'min(width, expected_thickness) and then
            viewport.get_geometry.width + vertical_bar.get_geometry.width
              <= width,
            "A narrow Scroll_Area clips the bar/gutter without overflow.");
        end loop;

        area.measure
          ((horizontal => (0, Guiyom.finite_limit(100)),
            vertical => (0, Guiyom.finite_limit(100))));
        area.arrange ((0, 0, 100, 100));
        Clair.Test.Assertions.assert_true (reporter,
          vertical_bar.is_visible and then not horizontal_bar.is_visible and then
          viewport.get_geometry.width =
            100 - Guiyom.Coord(expected_thickness) - 4 and then
          vertical_bar.get_geometry.x =
            100 - Guiyom.Coord(expected_thickness) and then
          vertical_bar.get_geometry.height = 100,
          "Theme and fractional display scale retain exact four-unit gutter.");

        child.requested_h := 10;
        area.arrange ((0, 0, 100, 100));
        Clair.Test.Assertions.assert_true (reporter,
          not vertical_bar.is_visible and then
          viewport.get_geometry.width = 100 and then
          viewport.get_geometry.height = 100,
          "Short content automatically releases the entire scrollbar strip.");
        child.requested_h := 200;
      end;
    end loop;

    Guiyom.Widget.release_live(vertical_bar);
    vertical_bar := null;
    Guiyom.Widget.release_live(horizontal_bar);
    horizontal_bar := null;
    Guiyom.Widget.release_live(viewport);
    viewport := null;
    Guiyom.Widget.destroy(root);
  exception
    when others =>
      if vertical_bar /= null then Guiyom.Widget.release_live(vertical_bar); end if;
      if horizontal_bar /= null then
        Guiyom.Widget.release_live(horizontal_bar);
      end if;
      if viewport /= null then Guiyom.Widget.release_live(viewport); end if;
      Guiyom.Widget.destroy(root);
      raise;
  end test_spacing_theme_and_short_content;

  procedure test_failed_adoption_after_commit
    (reporter : in out Clair.Test.Reporter.Context)
  is
    finalizations : aliased Natural := 0;
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe;
    area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
      Guiyom.Widget.Scroll_Area.create;
    content : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (finalizations'unchecked_access);
    viewport : Guiyom.Widget.Widget_Access := null;
    failure_observed : Boolean := False;
    content_retained : Boolean := False;
    adopted : Boolean := False;
    post_destroy_retained : Boolean := False;
    content_hold : constant Guiyom.Widget.Widget_Access := content;
  begin
    root.add_child (Guiyom.Widget.Widget_Access(area));
    viewport := Guiyom.Widget.Tester.retain_child_for_test (area.all, 1);
    content_retained := Guiyom.Widget.retain_live (content);
    if not content_retained then
      raise Program_Error with "Scroll Area content retain refused";
    end if;

    -- Widget.add_child can fail during the root invalidation that follows
    -- attachment. That failure must not make the Area lose child ownership.
    Guiyom.Widget.Tester.fail_next_root_layout_invalidation_for_test
      (root, constraint_failure => True);
    begin
      area.set_content (content);
    exception
      when Constraint_Error => failure_observed := True;
    end;
    adopted := Guiyom.Widget.Tester.has_child_for_test
      (viewport.all, content);
    Clair.Test.Assertions.assert_true
      (reporter,
       failure_observed and then adopted and then
       content.get_parent = viewport and then
       Guiyom.Widget.Tester.child_count_for_test (viewport.all) = 1,
       "Post-commit invalidation failure must preserve the viewport " &
       "as the single content owner.");

    Guiyom.Widget.release_live (viewport);
    viewport := null;
    if not adopted then
      Guiyom.Widget.destroy (content);
    end if;
    Guiyom.Widget.destroy (root);
    root := null;
    post_destroy_retained := Guiyom.Widget.retain_live (content_hold);
    if post_destroy_retained then
      Guiyom.Widget.release_live (content_hold);
    end if;
    Clair.Test.Assertions.assert_true
      (reporter,
       finalizations = 1 and then not post_destroy_retained,
       "Retirement after a failed adoption must finalize its content once.");
    Guiyom.Widget.release_live (content_hold);
    content_retained := False;
    content := null;
  exception
    when others =>
      if viewport /= null then
        Guiyom.Widget.release_live (viewport);
      end if;
      if content /= null and then not adopted then
        Guiyom.Widget.destroy (content);
      end if;
      if root /= null then
        Guiyom.Widget.destroy (root);
      end if;
      if content_retained then
        Guiyom.Widget.release_live (content_hold);
      end if;
      raise;
  end test_failed_adoption_after_commit;

  procedure test_factory_failure_retains_no_live_widgets
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Guiyom.Widget.Scroll_Area.Tester;
  begin
    -- Six independent per-call constructor failures, including after an
    -- attachment has committed but before the typed pointer was published.
    for point in Failure_Point loop
      for cycle in 1 .. 64 loop
        declare
          observed : constant Failure_Result :=
            exercise_construction_failure (point);
        begin
          Clair.Test.Assertions.assert_true
            (reporter,
             observed.original_storage_error and then
             observed.area_retired and then
             observed.pending_retired,
             "Scroll Area constructor rollback preserves Storage_Error " &
             "and retires both exact participants at " &
             Failure_Point'image(point) & " cycle" & Integer'image(cycle));
        end;
      end loop;
    end loop;

    -- Failed construction is not a global health flag: a later fresh Area
    -- must still admit and own content through ordinary APIs.
    declare
      area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
        Guiyom.Widget.Scroll_Area.create;
      owner : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access (area);
    begin
      area.set_content (Guiyom.Widget.Widget_Access'(new Probe));
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Widget.Tester.child_count_for_test (area.all) = 3,
         "Constructor failures must not poison an independent Area.");
      Guiyom.Widget.destroy (owner);
    exception
      when others =>
        Guiyom.Widget.destroy (owner);
        raise;
    end;
  end test_factory_failure_retains_no_live_widgets;

  procedure test_inflight_content_teardown
    (reporter : in out Clair.Test.Reporter.Context)
  is
    protected type Handoff_Gate is
      procedure arm;
      procedure enter_callback (hold : out Boolean);
      entry wait_for_callback;
      entry wait_for_release;
      procedure release_callback;
    private
      armed : Boolean := False;
      entered : Boolean := False;
      released : Boolean := False;
    end Handoff_Gate;

    protected body Handoff_Gate is
      procedure arm is
      begin
        armed := True;
      end arm;

      procedure enter_callback (hold : out Boolean) is
      begin
        hold := armed;
        if armed then
          armed := False;
          entered := True;
        end if;
      end enter_callback;

      entry wait_for_callback when entered is
      begin
        null;
      end wait_for_callback;

      entry wait_for_release when released is
      begin
        null;
      end wait_for_release;

      procedure release_callback is
      begin
        released := True;
      end release_callback;
    end Handoff_Gate;

    gate : Handoff_Gate;
    finalized : aliased Natural := 0;
    worker_completed : Boolean := False with Atomic;
    worker_failed : Boolean := False with Atomic;

    procedure on_layout_notification is
      hold : Boolean;
    begin
      gate.enter_callback (hold);
      if hold then
        gate.wait_for_release;
      end if;
    end on_layout_notification;

    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe
        (layout_callback => on_layout_notification'Unrestricted_Access);
    area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
      Guiyom.Widget.Scroll_Area.create;
    area_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(area);
    content : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (finalized'unchecked_access);
    area_held : Boolean := False;
    content_held : Boolean := False;
    area_dead, content_dead : Boolean;

    task type Content_Worker is
      entry start;
    end Content_Worker;

    task body Content_Worker is
    begin
      accept start;
      begin
        area.set_content (content);
        worker_completed := True;
      exception
        when others => worker_failed := True;
      end;
    end Content_Worker;
  begin
    root.add_child (area_ref);
    area_held := Guiyom.Widget.retain_live (area_ref);
    content_held := Guiyom.Widget.retain_live (content);
    if not area_held or else not content_held then
      raise Program_Error with "Cannot pin in-flight Scroll Area test operands";
    end if;

    declare
      worker : Content_Worker;
    begin
      gate.arm;
      worker.start;
      begin
        -- This callback runs after the child's parent transition is already
        -- committed and after the LCBS lock has been released.
        select
          gate.wait_for_callback;
        or
          delay 5.0;
          raise Program_Error with "Scroll Area handoff callback not reached";
        end select;
        Guiyom.Widget.destroy (root);
      exception
        when others =>
          gate.release_callback;
          raise;
      end;
      gate.release_callback;
      -- Worker joins at scope exit, including after parent destruction.
    end;

    area_dead := not Guiyom.Widget.retain_live (area_ref);
    content_dead := not Guiyom.Widget.retain_live (content);
    if not area_dead then
      Guiyom.Widget.release_live (area_ref);
    end if;
    if not content_dead then
      Guiyom.Widget.release_live (content);
    end if;
    Clair.Test.Assertions.assert_true
      (reporter,
       worker_completed and then not worker_failed and then
       root = null and then area_dead and then content_dead and then
       finalized = 1,
       "Parent destruction during post-commit callback must retire the " &
       "complete Area subtree and preserve one-time content finalization.");
    Guiyom.Widget.release_live (content);
    content_held := False;
    Guiyom.Widget.release_live (area_ref);
    area_held := False;
  exception
    when others =>
      gate.release_callback;
      if root /= null then
        Guiyom.Widget.destroy (root);
      end if;
      if content_held then
        Guiyom.Widget.release_live (content);
      end if;
      if area_held then
        Guiyom.Widget.release_live (area_ref);
      end if;
      raise;
  end test_inflight_content_teardown;

  procedure test_parallel_content_policy_and_destroy
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Outcome is (Pending, Success, Rejected, Unexpected);

    protected type Start_Gate is
      procedure arrive;
      entry all_ready;
      entry wait_start;
      procedure release_all;
    private
      ready : Natural := 0;
      released : Boolean := False;
    end Start_Gate;

    protected body Start_Gate is
      procedure arrive is
      begin
        ready := ready + 1;
      end arrive;

      entry all_ready when ready = 3 is
      begin
        null;
      end all_ready;

      entry wait_start when released is
      begin
        null;
      end wait_start;

      procedure release_all is
      begin
        released := True;
      end release_all;
    end Start_Gate;
  begin
    -- This is deliberately bounded pressure, not probabilistic evidence for
    -- every interleaving. The separate callback test fixes one exact order.
    for cycle in 1 .. 96 loop
      declare
        gate : Start_Gate;
        finalized : aliased Natural := 0;
        root : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Tester.create_root_endpoint_probe;
        area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
          Guiyom.Widget.Scroll_Area.create;
        area_ref : constant Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(area);
        content : constant Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Tester.create_probe (finalized'unchecked_access);
        viewport : Guiyom.Widget.Widget_Access := null;
        pinned_area, pinned_content : Boolean := False;
        content_result : Outcome := Pending with Atomic;
        policy_result : Outcome := Pending with Atomic;
        destroy_result : Outcome := Pending with Atomic;
        live_area, live_content, live_viewport : Boolean;
        rejected_content_valid : Boolean := True;

        task type Content_Worker;
        task body Content_Worker is
        begin
          gate.arrive;
          gate.wait_start;
          begin
            area.set_content (content);
            content_result := Success;
          exception
            when Program_Error => content_result := Rejected;
            when others => content_result := Unexpected;
          end;
        end Content_Worker;

        task type Policy_Worker;
        task body Policy_Worker is
          accepted : Boolean := False;
          rejected : Boolean := False;
        begin
          gate.arrive;
          gate.wait_start;
          for round in 1 .. 12 loop
            begin
              area.set_scroll_bar_policies
                ((if round mod 2 = 0 then Guiyom.Widget.Scroll_Area.Always
                 else Guiyom.Widget.Scroll_Area.Never),
                 (if round mod 3 = 0 then Guiyom.Widget.Scroll_Area.Automatic
                 else Guiyom.Widget.Scroll_Area.Always));
              accepted := True;
            exception
              when Program_Error =>
                rejected := True;
                exit;
              when others =>
                policy_result := Unexpected;
                exit;
            end;
          end loop;
          if policy_result = Pending then
            policy_result := (if accepted or else rejected then Success
                              else Unexpected);
          end if;
        end Policy_Worker;

        task type Destroy_Worker;
        task body Destroy_Worker is
        begin
          gate.arrive;
          gate.wait_start;
          begin
            Guiyom.Widget.destroy (root);
            destroy_result := Success;
          exception
            when others => destroy_result := Unexpected;
          end;
        end Destroy_Worker;
      begin
        root.add_child (area_ref);
        viewport := Guiyom.Widget.Tester.retain_child_for_test
          (area.all, 1);
        pinned_area := Guiyom.Widget.retain_live (area_ref);
        pinned_content := Guiyom.Widget.retain_live (content);
        if viewport = null or else not pinned_area or else
           not pinned_content
        then
          raise Program_Error with "Scroll Area race fixture pin failed";
        end if;

        declare
          worker_content : Content_Worker;
          worker_policy : Policy_Worker;
          worker_destroy : Destroy_Worker;
        begin
          begin
            select
              gate.all_ready;
            or
              delay 5.0;
              raise Program_Error with "Scroll Area workers not ready";
            end select;
          exception
            when others =>
              gate.release_all;
              raise;
          end;
          gate.release_all;
          -- All three tasks have terminated at the end of this block.
        end;

        live_area := Guiyom.Widget.retain_live (area_ref);
        live_content := Guiyom.Widget.retain_live (content);
        live_viewport := Guiyom.Widget.retain_live (viewport);
        if live_area then Guiyom.Widget.release_live (area_ref); end if;
        if live_content then Guiyom.Widget.release_live (content); end if;
        if live_viewport then Guiyom.Widget.release_live (viewport); end if;

        Clair.Test.Assertions.assert_true
          (reporter,
           destroy_result = Success and then
           content_result in Success | Rejected and then
           policy_result = Success and then root = null and then
           not live_area and then not live_viewport,
           "Concurrent content, visibility and parent destruction " &
           "must settle owned Area and Viewport at cycle" &
           Integer'image(cycle));

        if live_content then
          rejected_content_valid :=
            finalized = 0 and then content.get_parent = null;
          if rejected_content_valid then
            declare
              detached : Guiyom.Widget.Widget_Access := content;
            begin
              Guiyom.Widget.destroy (detached);
            end;
          end if;
        end if;
        Clair.Test.Assertions.assert_true
          (reporter, rejected_content_valid,
           "Rejected concurrent content remains detached and live.");
        Clair.Test.Assertions.assert_true
          (reporter, finalized = 1,
           "Exactly one content finalization after destruction race.");

        Guiyom.Widget.release_live (viewport);
        viewport := null;
        Guiyom.Widget.release_live (content);
        pinned_content := False;
        Guiyom.Widget.release_live (area_ref);
        pinned_area := False;
      exception
        when others =>
          if root /= null then
            Guiyom.Widget.destroy (root);
          end if;
          if viewport /= null then
            Guiyom.Widget.release_live (viewport);
          end if;
          if pinned_content then
            Guiyom.Widget.release_live (content);
          end if;
          if pinned_area then
            Guiyom.Widget.release_live (area_ref);
          end if;
          raise;
      end;
    end loop;
  end test_parallel_content_policy_and_destroy;

  procedure test_retiring_area_rejects_new_mutations
    (reporter : in out Clair.Test.Reporter.Context)
  is
    finalized : aliased Natural := 0;
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe;
    area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
      Guiyom.Widget.Scroll_Area.create;
    area_owner : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(area);
    viewport : Guiyom.Widget.Widget_Access := null;
    content : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (finalized'unchecked_access);
    rejected_content : Boolean := False;
    rejected_policy : Boolean := False;
  begin
    root.add_child (Guiyom.Widget.Widget_Access(area));
    viewport := Guiyom.Widget.Tester.retain_child_for_test
      (area.all, 1);
    -- This test-only transition closes Alive admission without completing
    -- finalization; an admitted operation must not start from this state.
    Guiyom.Widget.Tester.begin_finalization_for_test (area.all);
    begin
      area.set_content (content);
    exception
      when Program_Error => rejected_content := True;
    end;
    begin
      area.set_scroll_bar_policies
        (Guiyom.Widget.Scroll_Area.Always,
         Guiyom.Widget.Scroll_Area.Never);
    exception
      when Program_Error => rejected_policy := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected_content and then rejected_policy and then
       content.get_parent = null and then
       Guiyom.Widget.Tester.child_count_for_test(viewport.all) = 0,
       "A Destroying Area must reject content and policy admission " &
       "before publishing child ownership or policy.");
    Guiyom.Widget.release_live(viewport);
    viewport := null;
    -- The test seam leaves the child in Destroying without running its
    -- finalizer. Finish that exact child phase and detach it before asking
    -- its former parent to retire, as required by Widget lifecycle.
    Guiyom.Widget.destroy(area_owner);
    Guiyom.Widget.destroy(root);
    Clair.Test.Assertions.assert_true
      (reporter,
       area_owner = null and then root = null and then finalized = 0,
       "Rejected content remains separately owned after Area retirement.");
    Guiyom.Widget.destroy(content);
    Clair.Test.Assertions.assert_true
      (reporter, content = null and then finalized = 1,
       "Detached rejected content finalizes exactly once.");
  exception
    when others =>
      if viewport /= null then
        Guiyom.Widget.release_live(viewport);
      end if;
      if area_owner /= null then
        Guiyom.Widget.destroy(area_owner);
      end if;
      if root /= null then
        Guiyom.Widget.destroy(root);
      end if;
      if content /= null then
        Guiyom.Widget.destroy(content);
      end if;
      raise;
  end test_retiring_area_rejects_new_mutations;

  procedure test_direct_viewport_retirement
    (reporter : in out Clair.Test.Reporter.Context)
  is
    finalized : aliased Natural := 0;
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe;
    area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
      Guiyom.Widget.Scroll_Area.create;
    viewport : Guiyom.Widget.Widget_Access := null;
    viewport_owner : Guiyom.Widget.Widget_Access := null;
    child : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (finalized'unchecked_access);
    rejected_content : Boolean := False;
    attempted : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(new Probe);
    reactivated : Boolean := False;
    rejected_policy : Boolean := False;
    rejected_measure : Boolean := False;
  begin
    root.add_child (Guiyom.Widget.Widget_Access(area));
    viewport := Guiyom.Widget.Tester.retain_child_for_test(area.all, 1);
    if viewport = null then
      raise Program_Error with "Scroll Area viewport not found";
    end if;
    area.set_content (child);

    -- Directly retire the formerly parent-owned viewport. The composite
    -- cannot silently keep policy/geometry admission for a missing core.
    viewport_owner := viewport;
    Guiyom.Widget.destroy (viewport_owner);
    begin
      area.set_content (attempted);
    exception
      when Program_Error => rejected_content := True;
    end;
    begin
      area.set_scroll_bar_policies
        (Guiyom.Widget.Scroll_Area.Always,
         Guiyom.Widget.Scroll_Area.Never);
    exception
      when Program_Error => rejected_policy := True;
    end;
    begin
      area.measure
        ((horizontal => (0, Guiyom.finite_limit(100)),
          vertical => (0, Guiyom.finite_limit(100))));
    exception
      when Program_Error => rejected_measure := True;
    end;

    reactivated := Guiyom.Widget.retain_live(viewport);
    if reactivated then
      Guiyom.Widget.release_live(viewport);
    end if;
    Clair.Test.Assertions.assert_true
      (reporter,
       viewport_owner = null and then not reactivated and then
       Guiyom.Widget.Tester.child_count_for_test(area.all) = 2 and then
       rejected_content and then rejected_policy and then rejected_measure and then
       finalized = 1,
       "A directly retired viewport must invalidate the enclosing Area, " &
       "reject later mutation/layout and finalize its content once.");

    if attempted.get_parent = null then
      Guiyom.Widget.destroy (attempted);
    end if;
    Guiyom.Widget.release_live (viewport);
    viewport := null;
    Guiyom.Widget.destroy (root);
  exception
    when others =>
      if attempted /= null and then attempted.get_parent = null then
        Guiyom.Widget.destroy (attempted);
      end if;
      if viewport /= null then
        Guiyom.Widget.release_live (viewport);
      end if;
      if root /= null then
        Guiyom.Widget.destroy (root);
      end if;
      raise;
  end test_direct_viewport_retirement;

  procedure test_direct_scroll_bar_retirement
    (reporter : in out Clair.Test.Reporter.Context)
  is
  begin
    for bar_index in 2 .. 3 loop
      declare
        root : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Tester.create_root_endpoint_probe;
        area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
          Guiyom.Widget.Scroll_Area.create;
        bar : Guiyom.Widget.Widget_Access := null;
        bar_owner : Guiyom.Widget.Widget_Access := null;
        content : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access'(new Probe);
        rejected_content : Boolean := False;
        rejected_policy : Boolean := False;
        rejected_measure : Boolean := False;
      begin
        root.add_child (Guiyom.Widget.Widget_Access(area));
        bar := Guiyom.Widget.Tester.retain_child_for_test
          (area.all, bar_index);
        bar_owner := bar;
        Guiyom.Widget.destroy (bar_owner);

        begin
          area.set_content (content);
        exception
          when Program_Error => rejected_content := True;
        end;
        begin
          area.set_scroll_bar_policies
            (Guiyom.Widget.Scroll_Area.Always,
             Guiyom.Widget.Scroll_Area.Never);
        exception
          when Program_Error => rejected_policy := True;
        end;
        begin
          area.measure
            ((horizontal => (0, Guiyom.finite_limit(100)),
              vertical => (0, Guiyom.finite_limit(100))));
        exception
          when Program_Error => rejected_measure := True;
        end;

        Clair.Test.Assertions.assert_true
          (reporter,
           bar_owner = null and then
           Guiyom.Widget.Tester.child_count_for_test(area.all) = 2 and then
           rejected_content and then rejected_policy and then
           rejected_measure and then content.get_parent = null,
           "Directly retired scroll bar must terminate complete-composite " &
           "admission at index" & Integer'image(bar_index));

        Guiyom.Widget.destroy (content);
        Guiyom.Widget.release_live (bar);
        bar := null;
        Guiyom.Widget.destroy (root);
      exception
        when others =>
          if content /= null and then content.get_parent = null then
            Guiyom.Widget.destroy (content);
          end if;
          if bar /= null then
            Guiyom.Widget.release_live (bar);
          end if;
          if root /= null then
            Guiyom.Widget.destroy (root);
          end if;
          raise;
      end;
    end loop;
  end test_direct_scroll_bar_retirement;

  procedure test_direct_area_or_viewport_race
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Target_Kind is (Direct_Area, Direct_Viewport);
    type Outcome is (Pending, Completed, Rejected, Unexpected);

    protected type Start_Gate is
      procedure arrive;
      entry all_ready;
      entry wait_start;
      procedure release_all;
    private
      ready : Natural := 0;
      released : Boolean := False;
    end Start_Gate;

    protected body Start_Gate is
      procedure arrive is
      begin
        ready := ready + 1;
      end arrive;
      entry all_ready when ready = 3 is
      begin
        null;
      end all_ready;
      entry wait_start when released is
      begin
        null;
      end wait_start;
      procedure release_all is
      begin
        released := True;
      end release_all;
    end Start_Gate;
  begin
    for target in Target_Kind loop
      for cycle in 1 .. 48 loop
        declare
          gate : Start_Gate;
          finalized : aliased Natural := 0;
          root : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Tester.create_root_endpoint_probe;
          area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
            Guiyom.Widget.Scroll_Area.create;
          area_ref : constant Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(area);
          viewport : Guiyom.Widget.Widget_Access := null;
          content : constant Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Tester.create_probe (finalized'unchecked_access);
          target_owner : Guiyom.Widget.Widget_Access := null;
          area_pinned, content_pinned : Boolean := False;
          content_result : Outcome := Pending with Atomic;
          policy_result : Outcome := Pending with Atomic;
          destroy_result : Outcome := Pending with Atomic;
          was_area_alive : Boolean;
          was_viewport_alive : Boolean;
          was_content_alive : Boolean;
          post_retirement_rejected : Boolean := False;
          detached_content_valid : Boolean := True;

          task type Content_Worker;
          task body Content_Worker is
          begin
            gate.arrive;
            gate.wait_start;
            begin
              area.set_content (content);
              content_result := Completed;
            exception
              when Program_Error => content_result := Rejected;
              when others => content_result := Unexpected;
            end;
          end Content_Worker;

          task type Policy_Worker;
          task body Policy_Worker is
          begin
            gate.arrive;
            gate.wait_start;
            for round in 1 .. 12 loop
              begin
                area.set_scroll_bar_policies
                  ((if round mod 2 = 0
                    then Guiyom.Widget.Scroll_Area.Always
                    else Guiyom.Widget.Scroll_Area.Never),
                   Guiyom.Widget.Scroll_Area.Automatic);
                policy_result := Completed;
              exception
                when Program_Error =>
                  policy_result := Rejected;
                  exit;
                when others =>
                  policy_result := Unexpected;
                  exit;
              end;
            end loop;
          end Policy_Worker;

          task type Destroy_Worker;
          task body Destroy_Worker is
          begin
            gate.arrive;
            gate.wait_start;
            begin
              Guiyom.Widget.destroy (target_owner);
              destroy_result := Completed;
            exception
              when others => destroy_result := Unexpected;
            end;
          end Destroy_Worker;
        begin
          root.add_child (area_ref);
          viewport := Guiyom.Widget.Tester.retain_child_for_test
            (area.all, 1);
          area_pinned := Guiyom.Widget.retain_live (area_ref);
          content_pinned := Guiyom.Widget.retain_live (content);
          if viewport = null or else not area_pinned or else
             not content_pinned
          then
            raise Program_Error with "Direct race liveness fixture incomplete";
          end if;
          target_owner :=
            (if target = Direct_Area then area_ref else viewport);

          declare
            content_task : Content_Worker;
            policy_task : Policy_Worker;
            destroying_worker : Destroy_Worker;
          begin
            begin
              select
                gate.all_ready;
              or
                delay 5.0;
                raise Program_Error with "Direct race workers not ready";
              end select;
            exception
              when others =>
                gate.release_all;
                raise;
            end;
            gate.release_all;
          end;

          -- An in-flight finalizer may return Pending before peer tasks have
          -- left their callback; resume only after every worker has joined.
          for attempt in 1 .. 8 loop
            exit when target_owner = null;
            Guiyom.Widget.destroy (target_owner);
          end loop;

          was_area_alive := Guiyom.Widget.retain_live(area_ref);
          was_viewport_alive := Guiyom.Widget.retain_live(viewport);
          was_content_alive := Guiyom.Widget.retain_live(content);
          if was_area_alive then
            Guiyom.Widget.release_live(area_ref);
          end if;
          if was_viewport_alive then
            Guiyom.Widget.release_live(viewport);
          end if;
          if was_content_alive then
            Guiyom.Widget.release_live(content);
          end if;

          if target = Direct_Viewport then
            begin
              area.set_scroll_bar_policies
                (Guiyom.Widget.Scroll_Area.Always,
                 Guiyom.Widget.Scroll_Area.Never);
            exception
              when Program_Error => post_retirement_rejected := True;
            end;
          else
            post_retirement_rejected := True;
          end if;

          Clair.Test.Assertions.assert_true
            (reporter,
             target_owner = null and then
             destroy_result = Completed and then
             content_result in Completed | Rejected and then
             policy_result in Completed | Rejected and then
             not was_viewport_alive and then
             was_area_alive = (target = Direct_Viewport) and then
             post_retirement_rejected and then
             Guiyom.Widget.Tester.child_count_for_test(root.all) =
               (if target = Direct_Area then 0 else 1),
             "Direct component retirement must close missing internal " &
             "admission at " & Target_Kind'image(target) &
             " cycle" & Integer'image(cycle));

          if was_content_alive then
            detached_content_valid :=
              finalized = 0 and then content.get_parent = null;
            if detached_content_valid then
              declare
                detached : Guiyom.Widget.Widget_Access := content;
              begin
                Guiyom.Widget.destroy (detached);
              end;
            end if;
          end if;
          Clair.Test.Assertions.assert_true
            (reporter, detached_content_valid,
             "Rejected direct-race content must remain caller-owned.");
          Clair.Test.Assertions.assert_true
            (reporter, finalized = 1,
             "Direct component race must finalize content once.");

          Guiyom.Widget.destroy (root);
          Guiyom.Widget.release_live (viewport);
          viewport := null;
          Guiyom.Widget.release_live (content);
          content_pinned := False;
          Guiyom.Widget.release_live (area_ref);
          area_pinned := False;
        exception
          when others =>
            gate.release_all;
            if target_owner /= null then
              Guiyom.Widget.destroy (target_owner);
            end if;
            if root /= null then
              Guiyom.Widget.destroy (root);
            end if;
            if viewport /= null then
              Guiyom.Widget.release_live (viewport);
            end if;
            if content_pinned then
              Guiyom.Widget.release_live (content);
            end if;
            if area_pinned then
              Guiyom.Widget.release_live (area_ref);
            end if;
            raise;
        end;
      end loop;
    end loop;
  end test_direct_area_or_viewport_race;

  procedure test_interrupted_viewport_detach_after_commit
    (reporter : in out Clair.Test.Reporter.Context)
  is
    finalized : aliased Natural := 0;
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe;
    area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
      Guiyom.Widget.Scroll_Area.create;
    content : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (finalized'unchecked_access);
    viewport : Guiyom.Widget.Widget_Access := null;
    viewport_owner : Guiyom.Widget.Widget_Access := null;
    content_pinned : Boolean := False;
    injected : Boolean := False;
    rejected : Boolean := False;
    still_live : Boolean := False;
    context_lease : Guiyom.Widget.Scroll.Context_Lease;
  begin
    root.add_child (Guiyom.Widget.Widget_Access(area));
    viewport := Guiyom.Widget.Tester.retain_child_for_test
      (area.all, 1);
    if viewport = null then
      raise Program_Error with "Scroll Area detach fixture viewport missing";
    end if;
    area.set_content (content);
    content_pinned := Guiyom.Widget.retain_live (content);
    if not content_pinned then
      raise Program_Error with "Scroll Area detach fixture content not live";
    end if;
    Guiyom.Widget.Scroll.acquire
      (Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access
         (viewport).get_vertical_scroll_context.all, context_lease);

    -- The Widget parent transition commits before the out-of-LCBS layout
    -- notification. A failure here must not roll that ownership back.
    viewport_owner := viewport;
    Guiyom.Widget.Tester.fail_next_root_layout_invalidation_for_test
      (root, constraint_failure => True);
    begin
      Guiyom.Widget.destroy (viewport_owner);
    exception
      when Constraint_Error => injected := True;
    end;
    begin
      area.set_scroll_bar_policies
        (Guiyom.Widget.Scroll_Area.Always,
         Guiyom.Widget.Scroll_Area.Never);
    exception
      when Program_Error => rejected := True;
    end;
    still_live := Guiyom.Widget.retain_live (viewport);
    if still_live then
      Guiyom.Widget.release_live (viewport);
    end if;
    Clair.Test.Assertions.assert_true
      (reporter,
       injected and then viewport_owner /= null and then
       not still_live and then rejected and then
       not Guiyom.Widget.Tester.has_child_for_test
         (area.all, viewport) and then
       Guiyom.Widget.Tester.child_count_for_test (area.all) = 2 and then
       content.get_parent = viewport and then finalized = 0,
       "Failure after internal detach commit must retain only the exact " &
       "Viewport destroy obligation, without reviving Area structure.");

    Guiyom.Widget.destroy (viewport_owner);
    Clair.Test.Assertions.assert_true
      (reporter, viewport_owner = null and then finalized = 1,
       "Retry must complete the detached Viewport and content once.");
    begin
      Guiyom.Widget.destroy (root);
      if root /= null or else viewport_owner /= null then
        raise Program_Error with "Scroll Area terminal teardown remains pending";
      end if;
      Guiyom.Widget.release_live (content);
      content_pinned := False;
      Guiyom.Widget.release_live (viewport);
      viewport := null;
    exception
      when terminal : others =>
        stop_failed_scroll_fixture(terminal, terminal);
    end;
    Clair.Test.Assertions.assert_true
      (reporter, root = null and then
       Guiyom.Widget.Scroll.get_snapshot (context_lease).offset = 0,
       "An independently held Context lease survives supplying-Widget " &
       "storage reclamation.");
    begin
      Guiyom.Widget.Scroll.release (context_lease);
    exception
      when terminal : others =>
        stop_failed_scroll_fixture(terminal, terminal);
    end;
  exception
    when primary : others =>
      begin
        if viewport_owner /= null then
          Guiyom.Widget.destroy (viewport_owner);
        end if;
        if root /= null then
          Guiyom.Widget.destroy (root);
        end if;
        if viewport_owner /= null or else root /= null then
          raise Program_Error with "Scroll Area cleanup retains a Widget owner";
        end if;
        if content_pinned then
          Guiyom.Widget.release_live (content);
          content_pinned := False;
        end if;
        if viewport /= null then
          Guiyom.Widget.release_live (viewport);
          viewport := null;
        end if;
        -- Borrowed state: the Viewport owns observer closure. This client
        -- only releases its own lease after supplier teardown has completed.
        Guiyom.Widget.Scroll.release (context_lease);
      exception
        when secondary : others =>
          stop_failed_scroll_fixture(primary, secondary);
      end;
      raise;
  end test_interrupted_viewport_detach_after_commit;

  procedure test_interrupted_component_finalization
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Owner_Kind is (Direct_Viewport, Direct_Area);
    type Failure_Phase is (Pre_Child, Post_Child);
  begin
    for kind in Owner_Kind loop
      for phase in Failure_Phase loop
        declare
          pre_count : aliased Natural := 0;
          post_count : aliased Natural := 0;
          area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
            Guiyom.Widget.Scroll_Area.create;
          area_owner : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(area);
          viewport : Guiyom.Widget.Widget_Access := null;
          dying : Guiyom.Widget.Widget_Access := null;
          failed : Boolean := False;
          rejected : Boolean := False;
          first_error : Boolean := False;
          content : constant Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Tester.create_retrying_finalize_probe
              (pre_count'unchecked_access, post_count'unchecked_access,
               phase = Pre_Child, phase = Post_Child);
        begin
          viewport := Guiyom.Widget.Tester.retain_child_for_test
            (area.all, 1);
          if viewport = null then
            raise Program_Error with
              "Scroll Area interrupted finalize fixture missing viewport";
          end if;
          area.set_content (content);
          if kind = Direct_Area then
            dying := area_owner;
            area_owner := null;
          else
            dying := viewport;
          end if;

          begin
            Guiyom.Widget.destroy (dying);
          exception
            when fault : Program_Error =>
              failed := True;
              first_error := Ada.Exceptions.Exception_Message (fault) =
                (if phase = Pre_Child
                 then "Guiyom.Widget.Tester: injected pre-child finalization failure"
                 else "Guiyom.Widget.Tester: injected post-child finalization failure");
          end;
          begin
            area.set_scroll_bar_policies
              (Guiyom.Widget.Scroll_Area.Always,
               Guiyom.Widget.Scroll_Area.Never);
          exception
            when Program_Error => rejected := True;
          end;
          Clair.Test.Assertions.assert_true
            (reporter,
             failed and then first_error and then dying /= null and then
             rejected and then pre_count = 1 and then
             post_count = (if phase = Pre_Child then 0 else 1),
             "First interrupted child phase must retain exact owner and " &
             "close Area admission: " &
             Owner_Kind'image(kind) & Failure_Phase'image(phase));

          Guiyom.Widget.destroy (dying);
          Clair.Test.Assertions.assert_true
            (reporter,
             dying = null and then
             pre_count = (if phase = Pre_Child then 2 else 1) and then
             post_count = (if phase = Pre_Child then 1 else 2),
             "Retry must resume only the incomplete child phase, without " &
             "replaying a committed hook.");
          if area_owner /= null then
            Clair.Test.Assertions.assert_true
              (reporter,
               Guiyom.Widget.Tester.child_count_for_test (area.all) = 2,
               "Direct Viewport teardown leaves only the Area-owned bars.");
            Guiyom.Widget.destroy (area_owner);
          end if;
          Guiyom.Widget.release_live (viewport);
          viewport := null;
        exception
          when others =>
            if dying /= null then
              Guiyom.Widget.destroy (dying);
            end if;
            if area_owner /= null then
              Guiyom.Widget.destroy (area_owner);
            end if;
            if viewport /= null then
              Guiyom.Widget.release_live (viewport);
            end if;
            raise;
        end;
      end loop;
    end loop;
  end test_interrupted_component_finalization;

  procedure test_interrupted_after_content_commit
    (reporter : in out Clair.Test.Reporter.Context)
  is
    finalized : aliased Natural := 0;
    reclaimed : aliased Natural := 0;
    area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
      Guiyom.Widget.Scroll_Area.create;
    area_owner : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(area);
    content : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_finalize_rejecting_reclaim_probe
        (finalized'unchecked_access, reclaimed'unchecked_access);
    failed : Boolean := False;
    original_error : Boolean := False;
  begin
    area.set_content (content);
    begin
      Guiyom.Widget.destroy (area_owner);
    exception
      when fault : Program_Error =>
        failed := True;
        original_error := Ada.Exceptions.Exception_Message (fault) =
          "Guiyom.Widget.Tester: injected post-finalize failure";
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       failed and then original_error and then area_owner /= null and then
       finalized = 1 and then reclaimed = 0,
       "Failure after logical child commit keeps the exact parent/child " &
       "reclaim obligation; original error is not suppressed.");

    Guiyom.Widget.destroy (area_owner);
    Clair.Test.Assertions.assert_true
      (reporter,
       area_owner = null and then finalized = 1 and then reclaimed = 1,
       "Retry must reclaim the already-finalized child exactly once " &
       "without replaying its finalization.");
  exception
    when others =>
      if area_owner /= null then
        Guiyom.Widget.destroy (area_owner);
      end if;
      raise;
  end test_interrupted_after_content_commit;

  procedure test_precommit_owned_component_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Detach_Operation is (Remove_Live_Child, Destroy_Child);
  begin
    for operation in Detach_Operation loop
      for index in 1 .. 3 loop
        declare
          root : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Tester.create_root_endpoint_probe;
          area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
            Guiyom.Widget.Scroll_Area.Tester.create_precommit_fault_area;
          viewport : Guiyom.Widget.Widget_Access := null;
          target : Guiyom.Widget.Widget_Access := null;
          target_owner : Guiyom.Widget.Widget_Access := null;
          finalized : aliased Natural := 0;
          content : constant Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Tester.create_probe (finalized'unchecked_access);
          pinned_content : Boolean := False;
          fault_seen : Boolean := False;
          rejected : Boolean := False;
          retained : Boolean := False;
        begin
          root.add_child (Guiyom.Widget.Widget_Access(area));
          viewport := Guiyom.Widget.Tester.retain_child_for_test
            (area.all, 1);
          target := Guiyom.Widget.Tester.retain_child_for_test
            (area.all, index);
          if viewport = null or else target = null then
            raise Program_Error with
              "Scroll Area pre-commit fixture has missing internal child";
          end if;
          area.set_content (content);
          pinned_content := Guiyom.Widget.retain_live (content);
          if not pinned_content then
            raise Program_Error with "Scroll Area pre-commit content pin failed";
          end if;
          Guiyom.Widget.Scroll_Area.Tester.fail_next_precommit_detach_for_test
            (area.all, index);
          if operation = Destroy_Child then
            target_owner := target;
          end if;

          begin
            if operation = Remove_Live_Child then
              area.remove_child (target);
            else
              Guiyom.Widget.destroy (target_owner);
            end if;
          exception
            when error : Constraint_Error =>
              fault_seen := Ada.Exceptions.Exception_Message (error) =
                "Guiyom.Scroll_Area.Tester: injected pre-commit detach failure";
          end;

          Clair.Test.Assertions.assert_true
            (reporter,
             fault_seen and then
             Guiyom.Widget.Tester.child_count_for_test(area.all) = 3 and then
             Guiyom.Widget.Tester.has_child_for_test
               (area.all, target) and then
             (operation = Destroy_Child or else
              target.get_parent = Guiyom.Widget.Widget_Access(area)) and then
             content.get_parent = viewport and then finalized = 0 and then
             (target_owner /= null) = (operation = Destroy_Child),
             "Pre-commit failure preserves exact topology and caller's " &
             "direct-destroy obligation: " &
             Detach_Operation'image(operation) & Integer'image(index));

          if operation = Remove_Live_Child then
            area.set_scroll_bar_policies
              (Guiyom.Widget.Scroll_Area.Always,
               Guiyom.Widget.Scroll_Area.Never);
          else
            begin
              area.set_scroll_bar_policies
                (Guiyom.Widget.Scroll_Area.Always,
                 Guiyom.Widget.Scroll_Area.Never);
            exception
              when Program_Error => rejected := True;
            end;
          end if;
          Clair.Test.Assertions.assert_true
            (reporter,
             (operation = Remove_Live_Child or else rejected),
             "An Alive child still permits policy changes; Destroying " &
             "must close admission before detachment commits.");

          if operation = Remove_Live_Child then
            area.remove_child (target);
            Clair.Test.Assertions.assert_true
              (reporter, target.get_parent = null,
               "Retry detaches the still-live child exactly once.");
            target_owner := target;
          end if;
          Guiyom.Widget.destroy (target_owner);
          retained := Guiyom.Widget.retain_live (target);
          if retained then
            Guiyom.Widget.release_live (target);
          end if;
          Clair.Test.Assertions.assert_true
            (reporter,
             target_owner = null and then not retained and then
             Guiyom.Widget.Tester.child_count_for_test (area.all) = 2 and then
             not Guiyom.Widget.Tester.has_child_for_test
               (area.all, target) and then
             finalized = (if index = 1 then 1 else 0),
             "Retried detachment closes Area and finalizes exact subtree.");

          rejected := False;
          begin
            area.set_scroll_bar_policies
              (Guiyom.Widget.Scroll_Area.Never,
               Guiyom.Widget.Scroll_Area.Always);
          exception
            when Program_Error => rejected := True;
          end;
          Clair.Test.Assertions.assert_true
            (reporter, rejected,
             "Missing internal child permanently closes Area policy.");

          Guiyom.Widget.destroy (root);
          Clair.Test.Assertions.assert_true
            (reporter, root = null and then finalized = 1,
             "Remaining parts and content finalize exactly once.");
          Guiyom.Widget.release_live (content);
          pinned_content := False;
          Guiyom.Widget.release_live (target);
          target := null;
          Guiyom.Widget.release_live (viewport);
          viewport := null;
        exception
          when others =>
            if target_owner /= null then
              Guiyom.Widget.destroy (target_owner);
            end if;
            if root /= null then
              Guiyom.Widget.destroy (root);
            end if;
            if pinned_content then
              Guiyom.Widget.release_live (content);
            end if;
            if target /= null then
              Guiyom.Widget.release_live (target);
            end if;
            if viewport /= null then
              Guiyom.Widget.release_live (viewport);
            end if;
            raise;
        end;
      end loop;
    end loop;
  end test_precommit_owned_component_failure;

  procedure test_parent_after_failed_child_precommit
    (reporter : in out Clair.Test.Reporter.Context)
  is
  begin
    for index in 1 .. 3 loop
      declare
        finalized : aliased Natural := 0;
        area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
          Guiyom.Widget.Scroll_Area.Tester.create_precommit_fault_area;
        owner : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(area);
        target : Guiyom.Widget.Widget_Access := null;
        child_owner : Guiyom.Widget.Widget_Access := null;
        content : constant Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Tester.create_probe(finalized'unchecked_access);
        fault_seen : Boolean := False;
        parent_error : Boolean := False;
        pinned_area : Boolean := False;
        pinned_content : Boolean := False;
        parent_observation : Guiyom.Widget.Widget_Access := null;
      begin
        pinned_area := Guiyom.Widget.retain_live(owner);
        target := Guiyom.Widget.Tester.retain_child_for_test(area.all, index);
        area.set_content(content);
        pinned_content := Guiyom.Widget.retain_live(content);
        if not pinned_area or else target = null or else not pinned_content then
          raise Program_Error with "precommit overlap fixture incomplete";
        end if;

        child_owner := target;
        Guiyom.Widget.Scroll_Area.Tester.fail_next_precommit_detach_for_test
          (area.all, index);
        begin
          Guiyom.Widget.destroy(child_owner);
        exception
          when failure : Constraint_Error =>
            fault_seen := Ada.Exceptions.Exception_Message(failure) =
              "Guiyom.Scroll_Area.Tester: injected pre-commit detach failure";
        end;
        Clair.Test.Assertions.assert_true
          (reporter, fault_seen and then child_owner /= null and then
           Guiyom.Widget.Tester.has_child_for_test(area.all, target),
           "Pre-commit fault preserves original destroy obligation.");

        -- Parent teardown may run before the direct child caller retries.
        -- It must preserve the same child without acquiring new live work.
        begin
          Guiyom.Widget.destroy(owner);
        exception
          when Program_Error => parent_error := True;
        end;
        Clair.Test.Assertions.assert_true
          (reporter, not parent_error and then owner /= null and then
           Guiyom.Widget.Tester.has_child_for_test(area.all, target) and then
           target.get_parent = Guiyom.Widget.Widget_Access(area) and then
           finalized = 0,
           "Parent keeps a bounded pending child, not an invalid retain.");
        parent_observation := target.get_parent_retained;
        Clair.Test.Assertions.assert_true
          (reporter, parent_observation = null,
           "Normal parent observation cannot retain Destroying parent.");
        if parent_observation /= null then
          Guiyom.Widget.release_live(parent_observation);
        end if;

        Guiyom.Widget.destroy(child_owner);
        Clair.Test.Assertions.assert_true
          (reporter, child_owner = null and then
           not Guiyom.Widget.Tester.has_child_for_test(area.all, target) and then
           finalized = (if index = 1 then 1 else 0),
           "Child retries detach from Destroying parent without lost owner.");
        Guiyom.Widget.destroy(owner);
        Clair.Test.Assertions.assert_true
          (reporter, owner = null and then finalized = 1,
           "Parent completes exactly once after the child has detached.");

        Guiyom.Widget.release_live(target);
        target := null;
        Guiyom.Widget.release_live(content);
        pinned_content := False;
        Guiyom.Widget.release_live(Guiyom.Widget.Widget_Access(area));
        pinned_area := False;
      exception
        when others =>
          if child_owner /= null then
            Guiyom.Widget.destroy(child_owner);
          end if;
          if owner /= null then
            Guiyom.Widget.destroy(owner);
          end if;
          if target /= null then
            Guiyom.Widget.release_live(target);
          end if;
          if pinned_content then
            Guiyom.Widget.release_live(content);
          end if;
          if pinned_area then
            Guiyom.Widget.release_live(Guiyom.Widget.Widget_Access(area));
          end if;
          raise;
      end;
    end loop;
  end test_parent_after_failed_child_precommit;

  procedure test_parent_and_child_retry_concurrently
    (reporter : in out Clair.Test.Reporter.Context)
  is
    protected type Start_Gate is
      procedure arrive;
      entry all_ready;
      entry wait_start;
      procedure start;
    private
      ready : Natural := 0;
      released : Boolean := False;
    end Start_Gate;

    protected body Start_Gate is
      procedure arrive is
      begin
        ready := ready + 1;
      end arrive;
      entry all_ready when ready = 2 is
      begin
        null;
      end all_ready;
      entry wait_start when released is
      begin
        null;
      end wait_start;
      procedure start is
      begin
        released := True;
      end start;
    end Start_Gate;
  begin
    for index in 1 .. 3 loop
      for cycle in 1 .. 32 loop
        declare
          gate : Start_Gate;
          finalized : aliased Natural := 0;
          area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
            Guiyom.Widget.Scroll_Area.Tester.create_precommit_fault_area;
          owner : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(area);
          target : Guiyom.Widget.Widget_Access := null;
          child_owner : Guiyom.Widget.Widget_Access := null;
          content : constant Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Tester.create_probe(finalized'unchecked_access);
          parent_failed : Boolean := False with Atomic;
          child_failed : Boolean := False with Atomic;
          fault_seen : Boolean := False;
          retained : Boolean := False;
          area_pinned : Boolean := False;
          content_pinned : Boolean := False;

          task type Parent_Worker;
          task body Parent_Worker is
          begin
            gate.arrive;
            gate.wait_start;
            begin
              Guiyom.Widget.destroy(owner);
            exception
              when others => parent_failed := True;
            end;
          end Parent_Worker;

          task type Child_Worker;
          task body Child_Worker is
          begin
            gate.arrive;
            gate.wait_start;
            begin
              Guiyom.Widget.destroy(child_owner);
            exception
              when others => child_failed := True;
            end;
          end Child_Worker;
        begin
          area_pinned := Guiyom.Widget.retain_live(owner);
          target := Guiyom.Widget.Tester.retain_child_for_test(area.all, index);
          area.set_content(content);
          content_pinned := Guiyom.Widget.retain_live(content);
          if not area_pinned or else target = null or else not content_pinned then
            raise Program_Error with "concurrent overlap fixture incomplete";
          end if;
          child_owner := target;
          Guiyom.Widget.Scroll_Area.Tester.fail_next_precommit_detach_for_test
            (area.all, index);
          begin
            Guiyom.Widget.destroy(child_owner);
          exception
            when failure : Constraint_Error =>
              fault_seen := Ada.Exceptions.Exception_Message(failure) =
                "Guiyom.Scroll_Area.Tester: injected pre-commit detach failure";
          end;
          if not fault_seen or else child_owner = null then
            raise Program_Error with "concurrent overlap initial fault missing";
          end if;

          declare
            parent_task : Parent_Worker;
            child_task : Child_Worker;
          begin
            begin
              select
                gate.all_ready;
              or
                delay 5.0;
                raise Program_Error with "concurrent overlap workers not ready";
              end select;
            exception
              when others =>
                gate.start;
                raise;
            end;
            gate.start;
          end;

          Clair.Test.Assertions.assert_true
            (reporter, not parent_failed and then not child_failed and then
             child_owner = null,
             "Concurrent parent/child retirement must preserve both " &
             "owners' completion: index" & Integer'image(index) &
             " cycle" & Integer'image(cycle));

          if owner /= null then
            Guiyom.Widget.destroy(owner);
          end if;
          retained := Guiyom.Widget.retain_live(target);
          if retained then
            Guiyom.Widget.release_live(target);
          end if;
          Clair.Test.Assertions.assert_true
            (reporter, owner = null and then not retained and then
             finalized = 1,
             "Concurrent cleanup completes once after bounded owner resume.");

          Guiyom.Widget.release_live(target);
          target := null;
          Guiyom.Widget.release_live(content);
          content_pinned := False;
          Guiyom.Widget.release_live(Guiyom.Widget.Widget_Access(area));
          area_pinned := False;
        exception
          when others =>
            gate.start;
            if child_owner /= null then
              Guiyom.Widget.destroy(child_owner);
            end if;
            if owner /= null then
              Guiyom.Widget.destroy(owner);
            end if;
            if target /= null then
              Guiyom.Widget.release_live(target);
            end if;
            if content_pinned then
              Guiyom.Widget.release_live(content);
            end if;
            if area_pinned then
              Guiyom.Widget.release_live(Guiyom.Widget.Widget_Access(area));
            end if;
            raise;
        end;
      end loop;
    end loop;
  end test_parent_and_child_retry_concurrently;

  procedure test_nested_root_retirement_after_failed_child
    (reporter : in out Clair.Test.Reporter.Context)
  is
  begin
    for index in 1 .. 3 loop
      declare
        finalized : aliased Natural := 0;
        root : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Tester.create_root_endpoint_probe;
        area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
          Guiyom.Widget.Scroll_Area.Tester.create_precommit_fault_area;
        area_ref : constant Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(area);
        child : Guiyom.Widget.Widget_Access := null;
        child_owner : Guiyom.Widget.Widget_Access := null;
        content : constant Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Tester.create_probe(finalized'unchecked_access);
        fault_seen : Boolean := False;
        root_failed : Boolean := False;
        area_pinned : Boolean := False;
        content_pinned : Boolean := False;
        still_live : Boolean;
      begin
        root.add_child(area_ref);
        area_pinned := Guiyom.Widget.retain_live(area_ref);
        child := Guiyom.Widget.Tester.retain_child_for_test(area.all, index);
        area.set_content(content);
        content_pinned := Guiyom.Widget.retain_live(content);
        if not area_pinned or else child = null or else not content_pinned then
          raise Program_Error with "nested root overlap fixture incomplete";
        end if;
        child_owner := child;
        Guiyom.Widget.Scroll_Area.Tester.fail_next_precommit_detach_for_test
          (area.all, index);
        begin
          Guiyom.Widget.destroy(child_owner);
        exception
          when error : Constraint_Error =>
            fault_seen := Ada.Exceptions.Exception_Message(error) =
              "Guiyom.Scroll_Area.Tester: injected pre-commit detach failure";
        end;
        if not fault_seen or else child_owner = null then
          raise Program_Error with "nested root overlap fault not injected";
        end if;

        begin
          Guiyom.Widget.destroy(root);
        exception
          when Program_Error => root_failed := True;
        end;
        Clair.Test.Assertions.assert_true
          (reporter, not root_failed and then root /= null and then
           Guiyom.Widget.Tester.child_count_for_test(area.all) > 0 and then
           Guiyom.Widget.Tester.has_child_for_test(area.all, child) and then
           area.get_parent = null and then finalized = 0,
           "Root retains an exact pending Area cleanup after child failure.");

        Guiyom.Widget.destroy(child_owner);
        Clair.Test.Assertions.assert_true
          (reporter, child_owner = null and then
           not Guiyom.Widget.Tester.has_child_for_test(area.all, child),
           "Original child caller settles while detached Area is Destroying.");
        Guiyom.Widget.destroy(root);
        still_live := Guiyom.Widget.retain_live(area_ref);
        if still_live then
          Guiyom.Widget.release_live(area_ref);
        end if;
        Clair.Test.Assertions.assert_true
          (reporter, root = null and then not still_live and then
           finalized = 1,
           "Root resumed its exact child hold and finalized all owners once.");

        Guiyom.Widget.release_live(child);
        child := null;
        Guiyom.Widget.release_live(content);
        content_pinned := False;
        Guiyom.Widget.release_live(area_ref);
        area_pinned := False;
      exception
        when others =>
          if child_owner /= null then
            Guiyom.Widget.destroy(child_owner);
          end if;
          if root /= null then
            Guiyom.Widget.destroy(root);
          end if;
          if child /= null then
            Guiyom.Widget.release_live(child);
          end if;
          if content_pinned then
            Guiyom.Widget.release_live(content);
          end if;
          if area_pinned then
            Guiyom.Widget.release_live(area_ref);
          end if;
          raise;
      end;
    end loop;
  end test_nested_root_retirement_after_failed_child;

  procedure test_unstable_candidate_preserves_committed_state
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Areas renames Guiyom.Widget.Scroll_Area;
    package Windows renames Guiyom.Widget.Window;
    package WT renames Guiyom.Widget.Tester;
    package Window_Tester renames Guiyom.Widget.Window.Tester;

    session : aliased Guiyom.Session.Context;
    session_ready : Boolean := False;
    window : Windows.Handle := Windows.NULL_HANDLE;
    area : constant Areas.Scroll_Area_Access := Areas.create
      (horizontal_policy => Areas.Never,
       vertical_policy => Areas.Automatic,
       horizontal_axis => Guiyom.Widget.Scroll_Viewport.Constrained,
       vertical_axis => Guiyom.Widget.Scroll_Viewport.Scrollable,
       scroll_bar_spacing => 20);
    area_owner : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(area);
    area_adopted : Boolean := False;
    content : constant Breakpoint_Probe_Access := new Breakpoint_Probe;
    content_owner : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(content);
    content_adopted : Boolean := False;
    viewport : Guiyom.Widget.Widget_Access := null;
    vertical_bar : Guiyom.Widget.Widget_Access := null;
    scroll : Guiyom.Widget.Scroll.Context_Access := null;
    before_scroll : Guiyom.Widget.Scroll.Snapshot;
    after_scroll : Guiyom.Widget.Scroll.Snapshot;
    before_area : Guiyom.Rect;
    before_viewport : Guiyom.Rect;
    before_bar : Guiyom.Rect;
    before_content : Guiyom.Rect;
    before_arrange_calls : Natural;
    rejected : Boolean := False;
    original_error : Boolean := False;

    procedure cleanup is
    begin
      if vertical_bar /= null then
        Guiyom.Widget.release_live (vertical_bar);
        vertical_bar := null;
      end if;
      if viewport /= null then
        Guiyom.Widget.release_live (viewport);
        viewport := null;
      end if;
      if not window.is_null then
        Windows.destroy (window);
      end if;
      if not area_adopted and then area_owner /= null then
        Guiyom.Widget.destroy (area_owner);
      end if;
      if not content_adopted and then content_owner /= null then
        Guiyom.Widget.destroy (content_owner);
      end if;
      if session_ready then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_ready := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_ready := True;
    window := Windows.create
      (session'unchecked_access, (100, 100),
       "Scroll Area no fixed-point layout");
    area.set_content (content_owner);
    content_adopted := True;
    Windows.add_child (window, area_owner);
    area_adopted := True;
    Window_Tester.resolve_pending_layout_for_test (window, (100, 100));
    area.arrange ((0, 0, 100, 100));
    viewport := WT.retain_child_for_test (area.all, 1);
    vertical_bar := WT.retain_child_for_test (area.all, 3);
    if viewport = null or else vertical_bar = null then
      raise Program_Error with "Breakpoint fixture missing Scroll parts";
    end if;
    scroll := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access
      (viewport).get_vertical_scroll_context;
    Clair.Test.Assertions.assert_true
      (reporter, vertical_bar.is_visible,
       "Stable tall content must initially commit the vertical bar.");

    scroll.set_offset (13);
    before_scroll := scroll.get_snapshot;
    before_area := area.get_geometry;
    before_viewport := viewport.get_geometry;
    before_bar := vertical_bar.get_geometry;
    before_content := content.get_geometry;
    before_arrange_calls := content.arrange_calls;
    Clair.Test.Assertions.assert_true
      (reporter, before_scroll.offset = 13 and then
       before_scroll.content_extent = 140 and then
       before_scroll.viewport_extent = 100,
       "Stable baseline must have meaningful scroll geometry and offset.");

    content.unstable := True;
    begin
      area.arrange ((0, 0, 100, 100));
    exception
      when failure : Constraint_Error =>
        rejected := True;
        original_error := Ada.Exceptions.Exception_Message (failure) =
          "Guiyom.Scroll_Area: no stable scrollbar visibility configuration";
    end;
    after_scroll := scroll.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then original_error and then
       content.bad_measure_calls = 4 and then
       content.candidate_widths(1) = 100 and then
       content.candidate_widths(2) = 100 and then
       content.candidate_widths(3) < 90 and then
       content.candidate_widths(4) = content.candidate_widths(3),
       "All four candidate pairs must be measured once; a breakpoint " &
       "with no fixed point must reject without looping or fallback.");
    Clair.Test.Assertions.assert_true
      (reporter, after_scroll = before_scroll and then
       area.get_geometry = before_area and then
       viewport.get_geometry = before_viewport and then
       vertical_bar.get_geometry = before_bar and then
       content.get_geometry = before_content and then
       content.arrange_calls = before_arrange_calls and then
       vertical_bar.is_visible,
       "A failed candidate search cannot publish Context, Geometry, " &
       "content Arrange, or scrollbar visibility.");

    -- Exercise the real Window pending-layout owner, not merely the
    -- standalone Widget Arrange contract. A failed complete Window pass
    -- must retain its pending obligation for a future successful retry.
    Windows.invalidate_layout (window);
    Clair.Test.Assertions.assert_true
      (reporter, Window_Tester.is_layout_pending(window),
       "Explicit Window invalidation must arm a layout opportunity.");
    rejected := False;
    original_error := False;
    begin
      Window_Tester.resolve_pending_layout_for_test (window, (100, 100));
    exception
      when failure : Constraint_Error =>
        rejected := True;
        original_error := Ada.Exceptions.Exception_Message (failure) =
          "Guiyom.Scroll_Area: no stable scrollbar visibility configuration";
    end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected and then original_error and then
       Window_Tester.is_layout_pending(window) and then
       scroll.get_snapshot = before_scroll and then
       area.get_geometry = before_area and then
       viewport.get_geometry = before_viewport and then
       content.arrange_calls = before_arrange_calls and then
       vertical_bar.is_visible,
       "Failed Window layout must remain pending and preserve the last " &
       "committed Scroll geometry and input visibility.");

    -- A later valid content revision completes the same pending Window
    -- work without reusing stale candidates or keeping the old offset.
    content.unstable := False;
    content.short_content := True;
    Window_Tester.resolve_pending_layout_for_test (window, (100, 100));
    after_scroll := scroll.get_snapshot;
    -- Hiding the bar during recovery can legitimately enqueue a newer
    -- root invalidation; settle only bounded successive opportunities.
    for attempt in 1 .. 4 loop
      exit when not Window_Tester.is_layout_pending(window);
      Window_Tester.resolve_pending_layout_for_test (window, (100, 100));
    end loop;
    after_scroll := scroll.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter,
       not Window_Tester.is_layout_pending(window) and then
       not vertical_bar.is_visible and then
       after_scroll.viewport_extent = 100 and then
       after_scroll.content_extent = 24 and then
       after_scroll.offset = 0 and then
       content.arrange_calls >= before_arrange_calls + 1,
       "Recovery must commit short content, hide the bar, clamp offset, " &
       "and clear the exact pending layout obligation.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_unstable_candidate_preserves_committed_state;

  procedure test_two_session_sustained_resource_pressure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Scroll renames Guiyom.Widget.Scroll;
    package Areas renames Guiyom.Widget.Scroll_Area;
    package Windows renames Guiyom.Widget.Window;
    package WT renames Guiyom.Widget.Tester;
    package ST renames Guiyom.Session.Tester;
    use type Ada.Real_Time.Time;

    cycles_per_session : constant Positive := 512;
    type Lifetime_Stats is record
      finalized : aliased Natural := 0;
      completed : Natural := 0;
      peak_gc_pending : Natural := 0;
    end record;

    first : aliased Guiyom.Session.Context;
    second : aliased Guiyom.Session.Context;
    first_ready : Boolean := False;
    second_ready : Boolean := False;
    first_window : Windows.Handle := Windows.NULL_HANDLE;
    second_window : Windows.Handle := Windows.NULL_HANDLE;
    first_stats : aliased Lifetime_Stats;
    second_stats : aliased Lifetime_Stats;
    first_gc_baseline : Natural := 0;
    second_gc_baseline : Natural := 0;
    first_gc_final : Natural := 0;
    second_gc_final : Natural := 0;
    started : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;

    procedure exercise_one
      (session : in out Guiyom.Session.Context;
       window : in out Windows.Handle;
       stats : in out Lifetime_Stats;
       baseline : Natural;
       cycle : Positive)
    is
      area : constant Areas.Scroll_Area_Access := Areas.create;
      area_owner : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access(area);
      content : constant Probe_Access := new Probe;
      content_owner : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access(content);
      content_adopted : Boolean := False;
      viewport : Guiyom.Widget.Widget_Access := null;
      horizontal_bar : Guiyom.Widget.Widget_Access := null;
      vertical_bar : Guiyom.Widget.Widget_Access := null;
      window_root : Guiyom.Widget.Widget_Access := null;
      horizontal_lease : Scroll.Context_Lease;
      vertical_lease : Scroll.Context_Lease;
      horizontal_before, vertical_before : Scroll.Snapshot;
      expected_horizontal, expected_vertical : Boolean;
      pending : Natural;
    begin
      -- Alternate all four overflow combinations while both Window roots
      -- and independent Session/Runtime owners remain alive.
      case cycle mod 4 is
        when 0 =>
          content.requested_w := 40;
          content.requested_h := 40;
        when 1 =>
          content.requested_w := 240;
          content.requested_h := 300;
        when 2 =>
          content.requested_w := 40;
          content.requested_h := 300;
        when others =>
          content.requested_w := 240;
          content.requested_h := 40;
      end case;
      expected_horizontal := cycle mod 4 in 1 | 3;
      expected_vertical := cycle mod 4 in 1 | 2;
      content.finalization_count := stats.finalized'unchecked_access;

      area.set_content (content_owner);
      content_adopted := True;
      Windows.add_child (window, area_owner);
      viewport := WT.retain_child_for_test (area.all, 1);
      horizontal_bar := WT.retain_child_for_test (area.all, 2);
      vertical_bar := WT.retain_child_for_test (area.all, 3);
      if viewport = null or else horizontal_bar = null or else
         vertical_bar = null
      then
        raise Program_Error with "Sustained Scroll Area fixture missing parts";
      end if;
      Scroll.acquire
        (Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport)
           .get_horizontal_scroll_context.all, horizontal_lease);
      Scroll.acquire
        (Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport)
           .get_vertical_scroll_context.all, vertical_lease);

      area.set_scroll_bar_policies (Areas.Always, Areas.Never);
      area.arrange ((0, 0, 120, 96));
      if not horizontal_bar.is_visible or else vertical_bar.is_visible then
        raise Program_Error with "Horizontal forced policy not applied";
      end if;
      area.set_scroll_bar_policies (Areas.Never, Areas.Always);
      area.arrange ((0, 0, 120, 96));
      if horizontal_bar.is_visible or else not vertical_bar.is_visible then
        raise Program_Error with "Vertical forced policy not applied";
      end if;
      area.set_scroll_bar_policies (Areas.Automatic, Areas.Automatic);
      area.arrange ((0, 0, 120, 96));
      Clair.Test.Assertions.assert_true
        (reporter,
         horizontal_bar.is_visible = expected_horizontal and then
         vertical_bar.is_visible = expected_vertical,
         "Each Scroll Area lifecycle must resolve both automatic axes.");

      horizontal_before := Scroll.get_snapshot (horizontal_lease);
      vertical_before := Scroll.get_snapshot (vertical_lease);
      Clair.Test.Assertions.assert_true
        (reporter,
         WT.active_reference_count_for_test (horizontal_bar.all) = 2 and then
         WT.active_reference_count_for_test (vertical_bar.all) = 2 and then
         WT.active_reference_count_for_test (viewport.all) = 3,
         "Viewport owns exactly two observer pins, each Bar exactly one, " &
         "in addition to the test's storage retain.");

      Guiyom.Widget.destroy (area_owner);
      Clair.Test.Assertions.assert_true
        (reporter,
         area_owner = null and then stats.finalized = cycle and then
         WT.active_reference_count_for_test (horizontal_bar.all) = 1 and then
         WT.active_reference_count_for_test (vertical_bar.all) = 1 and then
         WT.active_reference_count_for_test (viewport.all) = 1,
         "Area teardown must finalize content exactly once and return all " &
         "four Scroll observer pins without releasing the test retains.");

      -- The Viewport's two Context objects and both Bars are now logically
      -- destroyed. Only these independently acquired state leases remain.
      Clair.Test.Assertions.assert_true
        (reporter,
         Scroll.get_snapshot (horizontal_lease) = horizontal_before and then
         Scroll.get_snapshot (vertical_lease) = vertical_before,
         "Retained Context leases preserve state beyond Viewport/Bar teardown.");
      Scroll.set_offset (horizontal_lease, Guiyom.Coord'Last);
      Scroll.set_offset (vertical_lease, Guiyom.Coord'Last);
      Scroll.move_distance (horizontal_lease, Guiyom.Coord'First);
      Scroll.move_distance (vertical_lease, Guiyom.Coord'First);
      Clair.Test.Assertions.assert_true
        (reporter,
         Scroll.get_snapshot (horizontal_lease).offset = 0 and then
         Scroll.get_snapshot (vertical_lease).offset = 0,
         "Post-teardown leased movement must clamp without stale observers.");
      begin
        Scroll.release (vertical_lease);
        Scroll.release (horizontal_lease);
        Guiyom.Widget.release_live (vertical_bar);
        vertical_bar := null;
        Guiyom.Widget.release_live (horizontal_bar);
        horizontal_bar := null;
        Guiyom.Widget.release_live (viewport);
        viewport := null;
      exception
        when terminal : others =>
          stop_failed_scroll_fixture(terminal, terminal);
      end;

      pending := ST.pending_widget_gc_count (session);
      stats.peak_gc_pending := Natural'max(stats.peak_gc_pending, pending);
      -- Every retained observer would prevent physical reclamation.
      -- Give the existing Session GC bounded opportunities, no sleep/poller.
      for attempt in 1 .. 32 loop
        exit when ST.pending_widget_gc_count(session) = baseline;
        ST.process_widget_gc_for_test (session);
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter,
         stats.finalized = cycle and then
         ST.pending_widget_gc_count(session) = baseline,
         "Each completed lifetime must return Session " &
         "Widget GC to its original pending count.");

      stats.completed := cycle;
      window_root := Windows.Tester.retain_widget_for_test (window);
      if window_root = null then
        raise Program_Error with "Sustained Scroll Area Window lost its root";
      end if;
      Clair.Test.Assertions.assert_true
        (reporter, WT.child_count_for_test (window_root.all) = 0,
         "A long-lived Window root must not retain retired Scroll Areas.");
      begin
        Guiyom.Widget.release_live (window_root);
        window_root := null;
      exception
        when terminal : others =>
          stop_failed_scroll_fixture(terminal, terminal);
      end;
    exception
      when primary : others =>
        begin
          if window_root /= null then
            Guiyom.Widget.release_live (window_root);
            window_root := null;
          end if;
          if area_owner /= null then
            Guiyom.Widget.destroy (area_owner);
          end if;
          if not content_adopted and then content_owner /= null then
            Guiyom.Widget.destroy (content_owner);
          end if;
          if area_owner /= null or else
             (not content_adopted and then content_owner /= null)
          then
            raise Program_Error with "Sustained Scroll Area cleanup retains a Widget owner";
          end if;
          Scroll.release (vertical_lease);
          Scroll.release (horizontal_lease);
          if vertical_bar /= null then
            Guiyom.Widget.release_live (vertical_bar);
            vertical_bar := null;
          end if;
          if horizontal_bar /= null then
            Guiyom.Widget.release_live (horizontal_bar);
            horizontal_bar := null;
          end if;
          if viewport /= null then
            Guiyom.Widget.release_live (viewport);
            viewport := null;
          end if;
        exception
          when secondary : others =>
            stop_failed_scroll_fixture(primary, secondary);
        end;
        raise;
    end exercise_one;

    procedure cleanup is
    begin
      if not first_window.is_null then
        Windows.destroy (first_window);
      end if;
      if not second_window.is_null then
        Windows.destroy (second_window);
      end if;
      if first_ready then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (first);
        first_ready := False;
      end if;
      if second_ready then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (second);
        second_ready := False;
      end if;
    end cleanup;

  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (first);
    first_ready := True;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (second);
    second_ready := True;
    first_window := Windows.create
      (first'unchecked_access, (160, 120), "Scroll Area soak A");
    second_window := Windows.create
      (second'unchecked_access, (160, 120), "Scroll Area soak B");
    first_gc_baseline := ST.pending_widget_gc_count (first);
    second_gc_baseline := ST.pending_widget_gc_count (second);

    for cycle in 1 .. cycles_per_session loop
      exercise_one
        (first, first_window, first_stats, first_gc_baseline, cycle);
      exercise_one
        (second, second_window, second_stats, second_gc_baseline, cycle);
    end loop;
    first_gc_final := ST.pending_widget_gc_count (first);
    Windows.destroy (first_window);
    Guiyom.Session.Reference_Runtime_Fixture.finalize (first);
    first_ready := False;

    -- One Session's Window/Runtime retirement cannot revoke the peer.
    Clair.Test.Assertions.assert_true
      (reporter, ST.runtime_lease_is_active_for_test (second),
       "The second independent Runtime lease survives first Session closure.");
    exercise_one
      (second, second_window, second_stats, second_gc_baseline,
       cycles_per_session + 1);
    second_gc_final := ST.pending_widget_gc_count (second);
    Windows.destroy (second_window);
    Guiyom.Session.Reference_Runtime_Fixture.finalize (second);

    Clair.Test.Assertions.assert_true
      (reporter,
       first_stats.finalized = cycles_per_session and then
       first_stats.completed = cycles_per_session and then
       second_stats.finalized = cycles_per_session + 1 and then
       second_stats.completed = cycles_per_session + 1 and then
       first_gc_final = first_gc_baseline and then
       second_gc_final = second_gc_baseline,
       "Two independent Sessions complete every content finalization " &
       "and return Widget GC to baseline.");
    Ada.Text_IO.Put_Line
      ("Scroll Area resource soak: completed A=" &
       Natural'image(first_stats.completed) &
       " B=" & Natural'image(second_stats.completed) &
       " peak-pending-GC=" &
       Natural'image(first_stats.peak_gc_pending) & "/" &
       Natural'image(second_stats.peak_gc_pending) &
       " end-GC-delta=" &
       Integer'image(Integer(first_gc_final) -
                     Integer(first_gc_baseline)) & "/" &
       Integer'image(Integer(second_gc_final) -
                     Integer(second_gc_baseline)) &
       " elapsed-seconds=" &
       Duration'image(Ada.Real_Time.To_Duration
         (Ada.Real_Time.Clock - started)));
  exception
    when others =>
      cleanup;
      raise;
  end test_two_session_sustained_resource_pressure;

  procedure test_window_routed_scroll_bar_input
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Areas renames Guiyom.Widget.Scroll_Area;
    package Windows renames Guiyom.Widget.Window;
    package Window_Tester renames Guiyom.Widget.Window.Tester;
    package Widget_Tester renames Guiyom.Widget.Tester;
    package Bar_Tester renames Guiyom.Widget.Scroll_Bar.Tester;
    package Events renames Guiyom.Events;
    package Scroll_State renames Guiyom.Widget.Scroll;

    -- Both layouts are real Window-owned Scroll_Area compositions. Event
    -- delivery uses the same Window hit testing and pointer capture logic
    -- as backend ingress, but events here are explicitly synthetic.
    for_vertical : constant array (Positive range 1 .. 2) of Boolean :=
      [True, False];
  begin
    for vertical of for_vertical loop
      declare
        session : aliased Guiyom.Session.Context;
        initialized : Boolean := False;
        window : Windows.Handle := Windows.NULL_HANDLE;
        window_root : Guiyom.Widget.Widget_Access := null;
        area : constant Areas.Scroll_Area_Access := Areas.create
          (horizontal_policy => (if vertical then Areas.Never else Areas.Always),
           vertical_policy => (if vertical then Areas.Always else Areas.Never),
           horizontal_axis =>
             (if vertical then Guiyom.Widget.Scroll_Viewport.Constrained
              else Guiyom.Widget.Scroll_Viewport.Scrollable),
           vertical_axis =>
             (if vertical then Guiyom.Widget.Scroll_Viewport.Scrollable
              else Guiyom.Widget.Scroll_Viewport.Constrained),
           scroll_bar_spacing => 4);
        area_owner : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(area);
        area_adopted : Boolean := False;
        content : constant Probe_Access := new Probe;
        content_owner : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(content);
        content_adopted : Boolean := False;
        viewport : Guiyom.Widget.Widget_Access := null;
        bar : Guiyom.Widget.Widget_Access := null;
        scroll : Scroll_State.Context_Access := null;
        bar_rect : Guiyom.Rect;
        viewport_rect : Guiyom.Rect;
        snapshot : Scroll_State.Snapshot;
        repeat_active : Boolean := False;
        repeat_pointer_valid : Boolean := False;
        expected_viewport_extent : constant Guiyom.Extent :=
          (if vertical then 120 else 160);
        label : constant String :=
          (if vertical then "Vertical" else "Horizontal");

        procedure dispatch_wheel
          (x, y, dx, dy : Guiyom.Coord;
           unit : Events.Scroll_Unit := Events.Scroll_Lines)
        is
          event : aliased Events.Event :=
            (kind => Events.Mouse_Wheel,
             wheel => (x => x, y => y, delta_x => dx, delta_y => dy,
                       unit => unit),
             others => <>);
        begin
          Window_Tester.dispatch_event_for_test
            (window, Events.Mouse_Wheel, event'access);
        end dispatch_wheel;

        procedure button
          (press : Boolean;
           major : Guiyom.Coord)
        is
          x : constant Guiyom.Coord :=
            (if vertical then bar_rect.x + bar_rect.width / 2
             else bar_rect.x + major);
          y : constant Guiyom.Coord :=
            (if vertical then bar_rect.y + major
             else bar_rect.y + bar_rect.height / 2);
          kind : constant Events.Event_Type :=
            (if press then Events.Mouse_Button_Press
             else Events.Mouse_Button_Release);
        begin
          if press then
            declare
              event : aliased Events.Event :=
                (kind => Events.Mouse_Button_Press,
                 button => (x => x, y => y, which => Events.Left,
                            others => <>),
                 others => <>);
            begin
              Window_Tester.dispatch_event_for_test
                (window, kind, event'access);
            end;
          else
            declare
              event : aliased Events.Event :=
                (kind => Events.Mouse_Button_Release,
                 button => (x => x, y => y, which => Events.Left,
                            others => <>),
                 others => <>);
            begin
              Window_Tester.dispatch_event_for_test
                (window, kind, event'access);
            end;
          end if;
        end button;

        procedure motion (major : Guiyom.Coord) is
          event : aliased Events.Event :=
            (kind => Events.Mouse_Motion,
             motion =>
               (x => (if vertical then bar_rect.x + bar_rect.width / 2
                      else bar_rect.x + major),
                y => (if vertical then bar_rect.y + major
                      else bar_rect.y + bar_rect.height / 2)),
             others => <>);
        begin
          Window_Tester.dispatch_event_for_test
            (window, Events.Mouse_Motion, event'access);
        end motion;

        function offset return Guiyom.Coord is
          (scroll.get_snapshot.offset);

        function major_extent return Guiyom.Coord is
          (if vertical then bar_rect.height else bar_rect.width);

        function bar_minor return Guiyom.Coord is
          (if vertical then bar_rect.x + bar_rect.width / 2
           else bar_rect.y + bar_rect.height / 2);

        procedure check (condition : Boolean; reason : String) is
        begin
          Clair.Test.Assertions.assert_true
            (reporter, condition, label & ": " & reason);
        end check;

        procedure cleanup is
        begin
          if bar /= null then
            Guiyom.Widget.release_live (bar);
            bar := null;
          end if;
          if viewport /= null then
            Guiyom.Widget.release_live (viewport);
            viewport := null;
          end if;
          if window_root /= null then
            Guiyom.Widget.release_live (window_root);
            window_root := null;
          end if;
          if not window.is_null then
            Windows.destroy (window);
          end if;
          if not area_adopted and then area_owner /= null then
            Guiyom.Widget.destroy (area_owner);
          end if;
          if not content_adopted and then content_owner /= null then
            Guiyom.Widget.destroy (content_owner);
          end if;
          if initialized then
            Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
            initialized := False;
          end if;
        end cleanup;
      begin
        content.requested_w := (if vertical then 100 else 720);
        content.requested_h := (if vertical then 720 else 80);
        Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
        initialized := True;
        window := Windows.create
          (session'unchecked_access, (160, 120),
           label & " Scroll Area input");
        area.set_content (content_owner);
        content_adopted := True;
        Windows.add_child (window, area_owner);
        area_adopted := True;
        Window_Tester.arrange_for_test
          (window, (x => 0, y => 0, width => 160, height => 120));
        window_root := Window_Tester.retain_widget_for_test (window);
        viewport := Widget_Tester.retain_child_for_test (area.all, 1);
        bar := Widget_Tester.retain_child_for_test
          (area.all, (if vertical then 3 else 2));
        if window_root = null or else viewport = null or else bar = null then
          raise Program_Error with "Scroll Area Window input fixture incomplete";
        end if;
        scroll :=
          (if vertical then
             Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport)
               .get_vertical_scroll_context
           else
             Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport)
               .get_horizontal_scroll_context);
        scroll.set_line_step (10);
        bar_rect := bar.get_geometry;
        viewport_rect := viewport.get_geometry;
        snapshot := scroll.get_snapshot;
        check
          (bar.is_visible and then snapshot.offset = 0 and then
           snapshot.viewport_extent = expected_viewport_extent and then
           snapshot.content_extent = 720 and then
           (if vertical then
              bar_rect.x > viewport_rect.width and then
              bar_rect.y = 0 and then
              bar_rect.height = 120
            else
              bar_rect.y > viewport_rect.height and then
              bar_rect.x = 0 and then
              bar_rect.width = 160),
           "Arranged Window must publish one visible axis bar and " &
           "the corresponding viewport Context.");

        -- Wheel over content traverses Window -> Area -> Viewport. Over the
        -- trailing bar it must instead target Bar, using the same Scroll owner.
        dispatch_wheel
          (20, 20, (if vertical then 0 else 2),
           (if vertical then 2 else 0));
        check (offset = 20,
          "Window-routed viewport wheel must move two configured lines.");
        dispatch_wheel
          ((if vertical then bar_minor else bar_rect.x + major_extent / 2),
           (if vertical then bar_rect.y + major_extent / 2 else bar_minor),
           (if vertical then 0 else 1),
           (if vertical then 1 else 0));
        check (offset = 30,
          "Window-routed bar wheel must share the viewport Context.");
        dispatch_wheel
          ((if vertical then bar_minor else bar_rect.x + major_extent / 2),
           (if vertical then bar_rect.y + major_extent / 2 else bar_minor),
           (if vertical then 0 else 7),
           (if vertical then 7 else 0),
           Events.Logical_Distance);
        check (offset = 37,
          "Precise wheel distance must preserve units through Area hit routing.");

        scroll.set_offset (30);
        button (True, major_extent - 5);
        check (offset = 40,
          "Trailing arrow must perform one immediate line movement.");
        Bar_Tester.capture_repeat_state_for_test
          (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(bar).all,
           repeat_active, repeat_pointer_valid);
        check (repeat_active and then repeat_pointer_valid,
          "Window-root pointer press must capture and admit held repeat.");
        Bar_Tester.set_repeat_deadline_offset_for_test
          (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(bar).all, -0.001);
        Widget_Tester.dispatch_captured_pointer_repeat_tick_for_test
          (window_root);
        check (offset = 50,
          "A due Window-root repeat tick must move exactly one more line.");
        button (False, major_extent - 5);
        Bar_Tester.capture_repeat_state_for_test
          (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(bar).all,
           repeat_active, repeat_pointer_valid);
        Widget_Tester.dispatch_captured_pointer_repeat_tick_for_test
          (window_root);
        check (offset = 50 and then
               not repeat_active and then not repeat_pointer_valid,
          "Release must retire repeat and block a stale Window tick.");

        scroll.set_offset (30);
        button (True, major_extent - 30);
        check (offset = 30 + Guiyom.Coord(expected_viewport_extent),
          "Trailing track must page one exact viewport extent.");
        button (False, major_extent - 30);

        -- At offset zero the thumb occupies the leading inner-track region.
        -- Move farther than its current travel and test clamping and capture.
        scroll.set_offset (0);
        button (True, 17);
        check (Widget_Tester.has_captured_widget_for_test(window_root.all),
          "Thumb press must establish Window-root pointer capture.");
        motion (major_extent - 25);
        snapshot := scroll.get_snapshot;
        check
          (snapshot.offset > 0 and then
           snapshot.offset <= snapshot.content_extent -
                              snapshot.viewport_extent,
           "Captured thumb motion must move and clamp the live Scroll owner.");
        declare
          held : constant Guiyom.Coord := offset;
        begin
          dispatch_wheel
            ((if vertical then bar_minor else bar_rect.x + 20),
             (if vertical then bar_rect.y + 20 else bar_minor),
             (if vertical then 0 else 1),
             (if vertical then 1 else 0));
          check (offset = held,
            "Wheel must not shift an active thumb-drag origin.");
        end;
        button (False, major_extent - 25);
        check (not Widget_Tester.has_captured_widget_for_test(window_root.all),
          "Thumb release must surrender the pointer capture.");

        scroll.set_offset (0);
        button (True, 17);
        check (Widget_Tester.has_captured_widget_for_test(window_root.all),
          "New thumb interaction must capture the current visible bar.");
        area.set_scroll_bar_policies (Areas.Never, Areas.Never);
        area.arrange ((0, 0, 160, 120));
        Bar_Tester.capture_repeat_state_for_test
          (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(bar).all,
           repeat_active, repeat_pointer_valid);
        check
          (not bar.is_visible and then not repeat_active and then
           not repeat_pointer_valid and then
           not Widget_Tester.has_captured_widget_for_test(window_root.all),
           "Hiding a captured Scroll Bar must retire drag/hold ownership.");
        motion (major_extent - 5);
        Widget_Tester.dispatch_captured_pointer_repeat_tick_for_test
          (window_root);
        check (offset = 0,
          "Hidden control cannot receive late captured motion or repeat.");

        -- Never hides the bar, not the scrollability of its Viewport.
        dispatch_wheel
          (20, 20, (if vertical then 0 else 1),
           (if vertical then 1 else 0));
        check (offset = 10,
          "Never policy must still permit scrolling over the viewport.");
        area.set_scroll_bar_policies
          ((if vertical then Areas.Never else Areas.Always),
           (if vertical then Areas.Always else Areas.Never));
        area.arrange ((0, 0, 160, 120));
        check (bar.is_visible,
          "Revealed bar must be live without resurrecting the old capture.");
        button (True, 5);
        check (offset = 0,
          "Newly revealed leading arrow must use the current offset.");
        button (False, 5);
        cleanup;
      exception
        when others =>
          cleanup;
          raise;
      end;
    end loop;
  end test_window_routed_scroll_bar_input;

  procedure test_layout_owned_bar_visibility
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Interfaces.Unsigned_64;
    package WT renames Guiyom.Widget.Tester;
    package WNT renames Guiyom.Widget.Window.Tester;
    package BT renames Guiyom.Widget.Scroll_Bar.Tester;
  begin
    for vertical in Boolean loop
      for dragging in Boolean loop
        declare
          session : aliased Guiyom.Session.Context;
          initialized : Boolean := False;
          cleanup_started, cleanup_finished : Boolean := False;
          window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
          root, viewport, bar, pending : Guiyom.Widget.Widget_Access := null;
          area : Guiyom.Widget.Scroll_Area.Scroll_Area_Access := null;
          content : Probe_Access := null;
          scroll : Guiyom.Widget.Scroll.Context_Access := null;
          batch : Guiyom.Render_Commands.Batch;
          rectangle : Guiyom.Rect;
          root_before, bar_before : Interfaces.Unsigned_64;
          holds_before : Natural;
          hidden_command_count : Natural;
          repeat_active, pointer_valid : Boolean := False;
          major : Guiyom.Coord;
          label : constant String :=
            (if vertical then "Vertical" else "Horizontal") &
            (if dragging then " drag: " else " repeat: ");
          procedure check (condition : Boolean; message : String) is
          begin
            Clair.Test.Assertions.assert_true(reporter, condition, label & message);
          end check;
          procedure arrange_area is
          begin
            area.measure
              ((horizontal => (0, Guiyom.finite_limit(160)),
                vertical => (0, Guiyom.finite_limit(120))));
            area.arrange((0, 0, 160, 120));
          end arrange_area;
          procedure button (press : Boolean) is
          begin
            if press then
              declare
                event : aliased Guiyom.Events.Event :=
                  (kind => Guiyom.Events.Mouse_Button_Press,
                   button =>
                     (x => rectangle.x + (if vertical then rectangle.width / 2 else major),
                      y => rectangle.y + (if vertical then major else rectangle.height / 2),
                      which => Guiyom.Events.Left, others => <>),
                   others => <>);
              begin
                WNT.dispatch_event_for_test(window, event.kind, event'Access);
              end;
            else
              declare
                event : aliased Guiyom.Events.Event :=
                  (kind => Guiyom.Events.Mouse_Button_Release,
                   button =>
                     (x => rectangle.x + (if vertical then rectangle.width / 2 else major),
                      y => rectangle.y + (if vertical then major else rectangle.height / 2),
                      which => Guiyom.Events.Left, others => <>),
                   others => <>);
              begin
                WNT.dispatch_event_for_test(window, event.kind, event'Access);
              end;
            end if;
          end button;
          procedure motion (position : Guiyom.Coord) is
            event : aliased Guiyom.Events.Event :=
              (kind => Guiyom.Events.Mouse_Motion,
               motion =>
                 (x => rectangle.x + (if vertical then rectangle.width / 2 else position),
                  y => rectangle.y + (if vertical then position else rectangle.height / 2)),
               others => <>);
          begin
            WNT.dispatch_event_for_test(window, event.kind, event'Access);
          end motion;
          procedure cleanup is
            procedure release (held : in out Guiyom.Widget.Widget_Access) is
              saved : constant Guiyom.Widget.Widget_Access := held;
            begin
              held := null;
              if saved /= null then Guiyom.Widget.release_live(saved); end if;
            end release;
          begin
            if cleanup_finished then
              return;
            elsif cleanup_started then
              raise Program_Error with "Automatic visibility fixture cleanup already failed";
            end if;
            cleanup_started := True;
            Guiyom.Render_Commands.clear(batch);
            if pending /= null then
              if pending.get_parent = null then
                Guiyom.Widget.destroy(pending);
                if pending /= null then
                  raise Program_Error with "Automatic visibility fixture detached cleanup remains pending";
                end if;
              else
                -- The live Window composition already owns this adoption.
                pending := null;
              end if;
            end if;
            release(bar);
            release(viewport);
            release(root);
            if not window.is_null then
              Guiyom.Widget.Window.destroy(window);
              if not window.is_null then
                raise Program_Error with "Automatic visibility fixture Window cleanup remains pending";
              end if;
            end if;
            if initialized then
              Guiyom.Session.Reference_Runtime_Fixture.finalize(session);
              initialized := False;
            end if;
            cleanup_finished := True;
          end cleanup;
        begin
          Guiyom.Session.Reference_Runtime_Fixture.initialize(session);
          initialized := True;
          window := Guiyom.Widget.Window.create
            (session'Unchecked_Access, (160, 120), "Layout-owned bar visibility");
          area := Guiyom.Widget.Scroll_Area.create;
          pending := Guiyom.Widget.Widget_Access(area);
          window.add_child(pending);
          pending := null;
          content := new Probe;
          pending := Guiyom.Widget.Widget_Access(content);
          content.requested_w := 30;
          content.requested_h := 30;
          area.set_content(pending);
          pending := null;
          WNT.arrange_for_test(window, (0, 0, 160, 120));
          root := WNT.retain_widget_for_test(window);
          viewport := WT.retain_child_for_test(area.all, 1);
          bar := WT.retain_child_for_test(area.all, (if vertical then 3 else 2));
          if root = null or else viewport = null or else bar = null then
            raise Program_Error with "Automatic visibility fixture lost its composition";
          end if;
          scroll :=
            (if vertical then
               Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).get_vertical_scroll_context
             else Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).get_horizontal_scroll_context);
          scroll.set_line_step(10);
          area.draw(batch);
          hidden_command_count := Natural(batch.commands.length);
          check(not bar.is_visible and then hidden_command_count > 0 and then
                viewport.get_geometry = (0, 0, 160, 120),
                "short content paints the viewport composition without a visible bar.");
          Guiyom.Render_Commands.clear(batch);

          if vertical then content.requested_h := 720; else content.requested_w := 720; end if;
          root_before := WT.layout_revision_for_test(root.all);
          bar_before := WT.layout_revision_for_test(bar.all);
          arrange_area;
          rectangle := bar.get_geometry;
          check(bar.is_visible and then
                WT.layout_revision_for_test(root.all) = root_before and then
                WT.layout_revision_for_test(bar.all) > bar_before,
                "derived hidden-to-shown visibility refreshes the bar without invalidating ancestor layout.");
          check((if vertical then
                   rectangle.x = viewport.get_geometry.width and then
                   rectangle.height = 120 and then rectangle.width > 0
                 else
                   rectangle.y = viewport.get_geometry.height and then
                   rectangle.width = 160 and then rectangle.height > 0),
                "shown bar and viewport publish matching hit-test geometry.");
          area.draw(batch);
          check(Natural(batch.commands.length) > hidden_command_count,
                "shown bar contributes draw commands to the Area composition.");
          Guiyom.Render_Commands.clear(batch);
          bar_before := WT.layout_revision_for_test(bar.all);
          arrange_area;
          check(WT.layout_revision_for_test(root.all) = root_before and then
                WT.layout_revision_for_test(bar.all) = bar_before,
                "unchanged derived visibility does not consume another freshness revision.");

          -- Public visibility remains a layout request, not layout publication.
          root_before := WT.layout_revision_for_test(root.all);
          bar.set_visible(False);
          check(WT.layout_revision_for_test(root.all) > root_before,
                "public set_visible still invalidates ancestor layout.");
          root_before := WT.layout_revision_for_test(root.all);
          arrange_area;
          check(bar.is_visible and then WT.layout_revision_for_test(root.all) = root_before,
                "Automatic layout restores the bar without a second ancestor invalidation.");

          major := (if dragging then 17 else
            (if vertical then rectangle.height else rectangle.width) - 5);
          -- Establish any ordinary Window hover hold before measuring the
          -- additional physical capture ownership created by the press.
          motion(major);
          holds_before := WT.active_reference_count_for_test(bar.all);
          button(True);
          check(WT.has_captured_widget_for_test(root.all) and then
                WT.has_captured_widget_for_test(area.all) and then
                WT.active_reference_count_for_test(bar.all) > holds_before,
                "fresh shown geometry routes a real Window press into the bar.");
          BT.capture_repeat_state_for_test
            (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(bar).all, repeat_active, pointer_valid);
          check((if dragging then scroll.get_offset = 0 else
                  scroll.get_offset = 10 and then repeat_active and then pointer_valid),
                "the admitted thumb/arrow has its expected drag or repeat state.");
          if dragging then
            motion(70);
            check(scroll.get_offset > 0, "captured thumb motion changes the live offset.");
          else
            BT.set_repeat_deadline_offset_for_test
              (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(bar).all, -0.001);
            WT.dispatch_captured_pointer_repeat_tick_for_test(root);
            check(scroll.get_offset = 20, "held arrow repeat remains genuinely admitted before concealment.");
          end if;

          content.requested_w := 30;
          content.requested_h := 30;
          root_before := WT.layout_revision_for_test(root.all);
          bar_before := WT.layout_revision_for_test(bar.all);
          arrange_area;
          BT.capture_repeat_state_for_test
            (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(bar).all, repeat_active, pointer_valid);
          check(not bar.is_visible and then
                WT.layout_revision_for_test(root.all) = root_before and then
                WT.layout_revision_for_test(bar.all) > bar_before and then
                viewport.get_geometry = (0, 0, 160, 120),
                "derived concealment refreshes local state and restores viewport without ancestor invalidation.");
          check(not repeat_active and then not pointer_valid and then
                not WT.has_captured_widget_for_test(root.all) and then
                not WT.has_captured_widget_for_test(area.all) and then
                WT.active_reference_count_for_test(bar.all) <= holds_before,
                "concealment retires held drag/repeat and settles physical routed holds.");
          area.draw(batch);
          -- Visibility is filtered by the owning composition, not by
          -- direct child.draw. The unchanged nonpainting Probe and restored
          -- viewport produce the same structural batch as the initial state.
          check(Natural(batch.commands.length) = hidden_command_count,
                "concealment restores the Area's viewport-only draw batch.");
          Guiyom.Render_Commands.clear(batch);
          button(False);
          WT.dispatch_captured_pointer_repeat_tick_for_test(root);
          check(scroll.get_offset = 0,
                "late release/repeat cannot revive the concealed bar interaction.");
          button(True);
          BT.capture_repeat_state_for_test
            (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(bar).all, repeat_active, pointer_valid);
          check(not repeat_active and then not pointer_valid and then scroll.get_offset = 0,
                "the old bar strip now hit-tests as viewport content, not a hidden bar.");
          button(False);
          cleanup;
        exception
          when primary : others =>
            begin cleanup;
            exception when secondary : others => stop_failed_scroll_fixture(primary, secondary); end;
            raise;
        end;
      end loop;
    end loop;
  end test_layout_owned_bar_visibility;

  procedure test_page_nested_boundary
    (reporter : in out Clair.Test.Reporter.Context)
  is
    area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
      Guiyom.Widget.Scroll_Area.create
        (Guiyom.Widget.Scroll_Area.Never, Guiyom.Widget.Scroll_Area.Never);
    owner : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(area);
    content : constant Probe_Access := new Probe;
    viewport : Guiyom.Widget.Widget_Access := null;
    h, v : Guiyom.Widget.Scroll.Context_Access;
    calls : Natural := 0;
    accepted : Boolean;
    function current return Boolean is
    begin
      calls := calls + 1;
      return True;
    end current;
    procedure cleanup is
    begin
      if viewport /= null then
        declare held : constant Guiyom.Widget.Widget_Access := viewport; begin
          viewport := null; Guiyom.Widget.release_live(held);
        end;
      end if;
      Guiyom.Widget.destroy(owner);
    end cleanup;
  begin
    content.requested_w := 350; content.requested_h := 450;
    -- Initialize the independent boundary before adoption, not by mutating
    -- authority behind an already-admitted page transaction.
    Guiyom.Widget.Tester.initialize_lock_boundary_for_test(content.all);
    area.set_content(Guiyom.Widget.Widget_Access(content));
    area.measure((horizontal => (0, Guiyom.finite_limit(100)),
                  vertical => (0, Guiyom.finite_limit(100))));
    area.arrange((0, 0, 100, 100));
    viewport := Guiyom.Widget.Tester.retain_child_for_test(area.all, 1);
    h := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).
      get_horizontal_scroll_context;
    v := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).
      get_vertical_scroll_context;
    Clair.Test.Assertions.assert_true(reporter,
      h.get_snapshot.viewport_extent = 100 and then v.get_snapshot.viewport_extent = 100 and then
      h.get_max_offset > 0 and then v.get_max_offset > 0,
      "Nested-boundary page fixture has actual arranged positive scrollable geometry.");
    accepted := Guiyom.Widget.Scroll_Area.Prepared.move_pages
      (area.all, 1, 1, owner, current'Access);
    Clair.Test.Assertions.assert_true(reporter, not accepted and then calls = 0 and then
      h.get_offset = 0 and then v.get_offset = 0,
      "Independent content boundary rejects before the page predicate or either offset mutation.");
    cleanup;
  exception when primary : others =>
    begin cleanup;
    exception when secondary : others => stop_failed_scroll_fixture(primary, secondary); end;
    raise;
  end test_page_nested_boundary;

  procedure test_qualified_page_scroll
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Scroll renames Guiyom.Widget.Scroll;
    package Prepared renames Guiyom.Widget.Scroll_Area.Prepared;
    area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
      Guiyom.Widget.Scroll_Area.create
        (Guiyom.Widget.Scroll_Area.Never, Guiyom.Widget.Scroll_Area.Never);
    owner : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(area);
    root, viewport : Guiyom.Widget.Widget_Access := null;
    foreign : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access'(new Probe);
    content : constant Probe_Access := new Probe;
    row : constant Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access'(new Probe);
    h, v : Scroll.Context_Access;
    token : Guiyom.Widget.Lock_Token;
    locked, accepted, rejected : Boolean := False;
    control, layout_revision, publication, pane_generation : Natural := 1;
    calls, notifications, commits, commit_before : Natural := 0;
    all_guarded, raise_guard : Boolean := True;
    raise_commit : Boolean := False;
    v_observer : Guiyom.Widget.Widget_Access := null;
    v_attached : Boolean := False;
    v_notifications : aliased Natural := 0;
    type Notification_Mode is (Idle, Reenter, Fail, Retire);
    mode : Notification_Mode := Idle;
    notified, off_lock, pair_visible, pending_owner, commit_visible, reentered : Boolean := False;

    procedure committed is
    begin
      commits := commits + 1;
      -- Deliberate internal invariant fault, not an allowed normal callback:
      -- the paired offsets already committed before this trusted hook runs.
      if raise_commit then
        raise Program_Error with "page commit invariant failure";
      end if;
    end committed;

    function current return Boolean is
    begin
      calls := calls + 1;
      all_guarded := all_guarded and then
        Guiyom.Widget.Tester.boundary_owned_by_current_task_for_test(root.all);
      if raise_guard then raise Program_Error with "page guard failure"; end if;
      return control = 1 and then layout_revision = 1 and then
        publication = 1 and then pane_generation = 1;
    end current;

    procedure on_layout is
      selected : constant Notification_Mode := mode;
    begin
      notifications := notifications + 1;
      mode := Idle;
      if selected = Idle then return; end if;
      notified := True;
      off_lock := not Guiyom.Widget.Tester.
        boundary_owned_by_current_task_for_test(root.all);
      pair_visible := h.get_offset = 100 and then v.get_offset = 100;
      commit_visible := commits = commit_before + 1;
      if selected = Reenter then
        reentered := Prepared.move_pages(area.all, 1, 1, root, current'Access, committed'Access);
        return;
      end if;
      if selected = Fail then raise Constraint_Error with "page observer failure"; end if;
      Guiyom.Widget.destroy(owner);
      pending_owner := owner /= null;
    end on_layout;

    procedure cleanup is
    begin
      mode := Idle;
      raise_commit := False;
      if v_attached then
        v_attached := False;
        Scroll.detach(v.all, v_observer);
      end if;
      Guiyom.Widget.destroy(v_observer);
      if locked then locked := False; Guiyom.Widget.release(token); end if;
      if viewport /= null then
        declare held : constant Guiyom.Widget.Widget_Access := viewport; begin
          viewport := null; Guiyom.Widget.release_live(held);
        end;
      end if;
      Guiyom.Widget.destroy(foreign);
      Guiyom.Widget.destroy(owner);
      Guiyom.Widget.destroy(root);
    end cleanup;

    function page (horizontal, vertical : Guiyom.Coord) return Boolean is
      (Prepared.move_pages(area.all, horizontal, vertical, root, current'Access, committed'Access));
  begin
    root := Guiyom.Widget.Tester.create_root_endpoint_probe
      (layout_callback => on_layout'Unrestricted_Access);
    root.add_child(owner);
    content.requested_w := 350; content.requested_h := 450;
    content.add_child(row);
    area.set_content(Guiyom.Widget.Widget_Access(content));
    row.set_focusable(True);
    Guiyom.Widget.Tester.request_root_probe_focus_for_test(root, row);
    raise_guard := False;
    Clair.Test.Assertions.assert_true(reporter, not page(1, 1),
      "Unarranged empty viewport rejects page movement.");
    area.measure((horizontal => (0, Guiyom.finite_limit(100)),
                  vertical => (0, Guiyom.finite_limit(100))));
    area.arrange((0, 0, 100, 100));
    row.arrange((0, 0, 20, 20));
    viewport := Guiyom.Widget.Tester.retain_child_for_test(area.all, 1);
    h := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).
      get_horizontal_scroll_context;
    v := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).
      get_vertical_scroll_context;
    declare held : constant Guiyom.Widget.Widget_Access := viewport; begin
      viewport := null; Guiyom.Widget.release_live(held);
    end;
    calls := 0;
    accepted := Prepared.move_pages(area.all, 1, 1, foreign, current'Access, committed'Access);
    Clair.Test.Assertions.assert_true(reporter, not accepted and then calls = 0 and then commits = 0,
      "Wrong page boundary rejects before invoking the current-state qualifier.");
    for stale in 1 .. 4 loop
      case stale is
        when 1 => control := 2;
        when 2 => layout_revision := 2;
        when 3 => publication := 2;
        when 4 => pane_generation := 3; -- Same pane identity with a newer admission generation.
      end case;
      Clair.Test.Assertions.assert_true(reporter,
        not page(1, 1) and then h.get_offset = 0 and then v.get_offset = 0 and then commits = 0,
        "Stale control/layout/publication/pane generation rejects the complete page transaction.");
      control := 1; layout_revision := 1; publication := 1; pane_generation := 1;
    end loop;
    raise_guard := True;
    begin accepted := page(1, 1);
    exception when e : Program_Error =>
      if Ada.Exceptions.Exception_Message(e) /= "page guard failure" then raise; end if;
      rejected := True;
    end;
    raise_guard := False;
    Clair.Test.Assertions.assert_true(reporter, rejected and then
      h.get_offset = 0 and then v.get_offset = 0,
      "Qualifier exception leaves both page offsets unchanged.");
    area.acquire(token); locked := True; rejected := False;
    begin accepted := page(1, 1);
    exception when e : Program_Error =>
      if Ada.Exceptions.Exception_Message(e) /=
        "Guiyom.Scroll_Area.ensure_visible requires off-LCBS caller"
      then raise; end if;
      rejected := True;
    end;
    Clair.Test.Assertions.assert_true(reporter, rejected and then
      Guiyom.Widget.Tester.boundary_owned_by_current_task_for_test(root.all) and then
      h.get_offset = 0 and then v.get_offset = 0,
      "Preheld LCBS page call rejects without consuming the caller boundary.");
    locked := False; Guiyom.Widget.release(token);
    content.set_focusable(True);
    Guiyom.Widget.Tester.request_root_probe_focus_for_test
      (root, Guiyom.Widget.Widget_Access(content));
    Clair.Test.Assertions.assert_true(reporter,
      page(1, 0) and then content.is_focused and then h.get_offset = 100,
      "A fresh page intent preserves the currently focused target rather than requiring an old Focus generation.");
    accepted := page(-1, 0);
    Guiyom.Widget.Tester.request_root_probe_focus_for_test(root, row);
    Clair.Test.Assertions.assert_true(reporter, page(2, 2) and then
      h.get_offset = 200 and then v.get_offset = 200 and then row.is_focused,
      "Two-axis page counts commit exact viewport multiples without changing focus.");
    Clair.Test.Assertions.assert_true(reporter, page(1, 1) and then
      h.get_offset = 250 and then v.get_offset = 300,
      "Page movement independently clamps the shorter axis.");
    Clair.Test.Assertions.assert_true(reporter, page(1, 1) and then
      h.get_offset = 250 and then v.get_offset = 350,
      "Remaining axis movement remains accepted when the other axis is clamped.");
    declare
      before : constant Natural := notifications;
      committed_before : constant Natural := commits;
    begin
      Clair.Test.Assertions.assert_true(reporter, not page(1, 1) and then not page(0, 0) and then
        notifications = before and then commits = committed_before and then
        h.get_offset = 250 and then v.get_offset = 350,
        "Fully clamped and zero-page operations neither move nor notify observers.");
    end;
    Clair.Test.Assertions.assert_true(reporter, page(Guiyom.Coord'First, Guiyom.Coord'First) and then
      h.get_offset = 0 and then v.get_offset = 0,
      "Extreme negative page counts clamp without multiplication overflow.");
    Clair.Test.Assertions.assert_true(reporter, page(Guiyom.Coord'Last, Guiyom.Coord'Last) and then
      h.get_offset = 250 and then v.get_offset = 350 and then all_guarded,
      "Extreme positive page counts clamp under the exact existing root boundary.");
    accepted := page(Guiyom.Coord'First, Guiyom.Coord'First);
    commit_before := commits; mode := Reenter;
    accepted := page(1, 1);
    Clair.Test.Assertions.assert_true(reporter,
      accepted and then reentered and then commit_visible and then off_lock and then
      pair_visible and then commits = commit_before + 2 and then
      h.get_offset = 200 and then v.get_offset = 200,
      "Commit hook publishes before observer reentry; newer movement is not overwritten afterward.");
    accepted := page(Guiyom.Coord'First, Guiyom.Coord'First);
    commit_before := commits;
    mode := Fail; rejected := False;
    begin accepted := page(1, 1);
    exception when e : Constraint_Error =>
      if Ada.Exceptions.Exception_Message(e) /= "page observer failure" then raise; end if;
      rejected := True;
    end;
    Clair.Test.Assertions.assert_true(reporter,
      rejected and then notified and then off_lock and then pair_visible and then commit_visible and then
      h.get_offset = 100 and then v.get_offset = 100,
      "Observer failure preserves committed page offsets and runs outside LCBS.");
    accepted := page(Guiyom.Coord'First, Guiyom.Coord'First);
    v_observer := Guiyom.Widget.Tester.create_root_endpoint_probe
      (layout_invalidation_counter => v_notifications'Access);
    Scroll.attach(v.all, v_observer); v_attached := True;
    declare
      v_before : constant Natural := v_notifications;
      holds_before : constant Natural :=
        Guiyom.Widget.Tester.active_reference_count_for_test(area.all);
    begin
      commit_before := commits;
      mode := Fail; notified := False; rejected := False; raise_commit := True;
      begin
        accepted := page(1, 1);
      exception
        when e : Program_Error =>
          rejected := Ada.Exceptions.Exception_Message(e) =
            "page commit invariant failure; scroll-offset cleanup: " &
            Ada.Exceptions.Exception_Name(Constraint_Error'Identity) &
            ": page observer failure";
      end;
      raise_commit := False;
      Clair.Test.Assertions.assert_true(reporter,
        rejected and then notified and then off_lock and then pair_visible and then
        commit_visible and then v_notifications = v_before + 1 and then
        h.get_offset = 100 and then v.get_offset = 100 and then
        Guiyom.Widget.Tester.active_reference_count_for_test(area.all) = holds_before,
        "Postcommit invariant failure retains its identity and primary text, records secondary observer failure, and settles both notifications and Area holds.");
      Clair.Test.Assertions.assert_true(reporter,
        page(-1, -1) and then h.get_offset = 0 and then v.get_offset = 0,
        "Fresh page admission succeeds after combined postcommit and observer failure.");
    end;
    v_attached := False; Scroll.detach(v.all, v_observer);
    Guiyom.Widget.destroy(v_observer);
    commit_before := commits; mode := Retire; notified := False;
    accepted := page(1, 1);
    Clair.Test.Assertions.assert_true(reporter,
      accepted and then notified and then off_lock and then pair_visible and then commit_visible and then pending_owner,
      "Observer destruction safely leaves the supplying Area Pending until notification drains.");
    Guiyom.Widget.destroy(owner);
    Clair.Test.Assertions.assert_true(reporter, owner = null,
      "One post-notification retry settles the page-scrolling Area owner.");
    cleanup;
  exception
    when primary : others =>
      begin cleanup;
      exception when secondary : others => stop_failed_scroll_fixture(primary, secondary); end;
      raise;
  end test_qualified_page_scroll;

  procedure test_ensure_visible
    (reporter : in out Clair.Test.Reporter.Context)
  is
    area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
      Guiyom.Widget.Scroll_Area.create
        (Guiyom.Widget.Scroll_Area.Never, Guiyom.Widget.Scroll_Area.Never);
    owner : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(area);
    content : constant Probe_Access := new Probe;
    row : constant Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access'(new Probe);
    foreign : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access'(new Probe);
    viewport : Guiyom.Widget.Widget_Access := null;
    h, v : Guiyom.Widget.Scroll.Context_Access;
    before_h, before_v : Guiyom.Widget.Scroll.Snapshot;
    token : Guiyom.Widget.Lock_Token;
    locked, rejected : Boolean := False;
    accepted : Boolean;
    procedure cleanup is
    begin
      if locked then locked := False; Guiyom.Widget.release(token); end if;
      if viewport /= null then
        Guiyom.Widget.release_live(viewport); viewport := null;
      end if;
      Guiyom.Widget.destroy(foreign);
      Guiyom.Widget.destroy(owner);
    end cleanup;
  begin
    content.requested_w := 300; content.requested_h := 400;
    content.add_child(row);
    area.set_content(Guiyom.Widget.Widget_Access(content));
    area.measure((horizontal => (0, Guiyom.finite_limit(100)),
                  vertical => (0, Guiyom.finite_limit(100))));
    area.arrange((0, 0, 100, 100));
    row.arrange((250, 350, 20, 20));
    viewport := Guiyom.Widget.Tester.retain_child_for_test(area.all, 1);
    h := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).
      get_horizontal_scroll_context;
    v := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).
      get_vertical_scroll_context;
    Clair.Test.Assertions.assert_true(reporter,
      not Guiyom.Widget.Tester.boundary_owned_by_current_task_for_test(area.all) and then
      not Guiyom.Widget.Tester.boundary_owned_by_current_task_for_test(row.all),
      "Boundary ownership oracle is negative for unlocked root and descendant.");
    area.acquire(token); locked := True;
    Clair.Test.Assertions.assert_true(reporter,
      Guiyom.Widget.Tester.boundary_owned_by_current_task_for_test(area.all) and then
      Guiyom.Widget.Tester.boundary_owned_by_current_task_for_test(row.all),
      "Boundary ownership oracle recognizes locked self-root and cached descendant.");
    locked := False; Guiyom.Widget.release(token);
    Clair.Test.Assertions.assert_true(reporter,
      not Guiyom.Widget.Tester.boundary_owned_by_current_task_for_test(area.all) and then
      not Guiyom.Widget.Tester.boundary_owned_by_current_task_for_test(row.all),
      "Boundary ownership oracle becomes negative again after root release.");
    declare
      control, layout, focus_generation : Natural := 1;
      calls : Natural := 0;
      raise_guard, guard_failed : Boolean := False;
      all_guarded : Boolean := True;
      function current return Boolean is
      begin
        calls := calls + 1;
        all_guarded := all_guarded and then
          Guiyom.Widget.Tester.boundary_owned_by_current_task_for_test(area.all);
        if raise_guard then raise Program_Error with "qualified reveal invariant"; end if;
        return control = 1 and then layout = 1 and then focus_generation = 1;
      end current;
    begin
      accepted := Guiyom.Widget.Scroll_Area.Prepared.ensure_visible
        (area.all, row, False, foreign, current'Access);
      Clair.Test.Assertions.assert_true(reporter, not accepted and then calls = 0,
        "Wrong current root rejects before invoking the captured Window qualifier.");
      for stale in 1 .. 3 loop
        case stale is
          when 1 => control := 2;
          when 2 => layout := 2;
          when 3 => focus_generation := 3; -- A -> B -> A, same target identity.
        end case;
        accepted := Guiyom.Widget.Scroll_Area.Prepared.ensure_visible
          (area.all, row, False, Guiyom.Widget.Widget_Access(area), current'Access);
        Clair.Test.Assertions.assert_true(reporter, not accepted and then
          Guiyom.Widget.Scroll.get_offset(h.all) = 0 and then
          Guiyom.Widget.Scroll.get_offset(v.all) = 0,
          "Stale control/layout/ABA qualification rejects the complete offset pair.");
        control := 1; layout := 1; focus_generation := 1;
      end loop;
      raise_guard := True;
      begin
        accepted := Guiyom.Widget.Scroll_Area.Prepared.ensure_visible
          (area.all, row, False, Guiyom.Widget.Widget_Access(area), current'Access);
      exception
        when e : Program_Error =>
          guard_failed := Ada.Exceptions.Exception_Message(e) = "qualified reveal invariant";
      end;
      Clair.Test.Assertions.assert_true(reporter, guard_failed and then
        Guiyom.Widget.Scroll.get_offset(h.all) = 0 and then
        Guiyom.Widget.Scroll.get_offset(v.all) = 0,
        "Qualifier invariant failure settles locks without partial offset commit.");
      raise_guard := False;
      accepted := Guiyom.Widget.Scroll_Area.Prepared.ensure_visible
        (area.all, row, False, Guiyom.Widget.Widget_Access(area), current'Access);
      Ada.Text_IO.Put_Line("ENSURE_VISIBLE_GUARDED accepted=" & Boolean'Image(accepted) &
        " guarded=" & Boolean'Image(all_guarded) & " calls=" & Natural'Image(calls) &
        " h=" & Guiyom.Coord'Image(Guiyom.Widget.Scroll.get_offset(h.all)) &
        " v=" & Guiyom.Coord'Image(Guiyom.Widget.Scroll.get_offset(v.all)));
      Clair.Test.Assertions.assert_true(reporter, accepted and then all_guarded and then
        calls = 5 and then Guiyom.Widget.Scroll.get_offset(h.all) = 170 and then
        Guiyom.Widget.Scroll.get_offset(v.all) = 270,
        "Current built-in qualification commits both axes under one root admission.");
    end;
    Clair.Test.Assertions.assert_true(reporter,
      area.ensure_visible(row) and then
      Guiyom.Widget.Scroll.get_offset(h.all) = 170 and then
      Guiyom.Widget.Scroll.get_offset(v.all) = 270,
      "Ensure-visible commits both minimal offsets for a descendant.");
    before_h := Guiyom.Widget.Scroll.get_snapshot(h.all);
    before_v := Guiyom.Widget.Scroll.get_snapshot(v.all);
    Clair.Test.Assertions.assert_true(reporter, area.ensure_visible(row) and then
      Guiyom.Widget.Scroll.get_snapshot(h.all) = before_h and then
      Guiyom.Widget.Scroll.get_snapshot(v.all) = before_v,
      "Already-visible admission does not move either axis.");
    area.arrange((0, 0, 100, 100));
    row.arrange((30, 40, 150, 160));
    for attempt in 1 .. 16 loop
      accepted := area.ensure_visible(row);
      Clair.Test.Assertions.assert_true(reporter, accepted and then
        Guiyom.Widget.Scroll.get_offset(h.all) = 30 and then
        Guiyom.Widget.Scroll.get_offset(v.all) = 40,
        "Oversized rows stay leading-aligned without edge oscillation.");
      area.arrange((0, 0, 100, 100));
    end loop;
    before_h := Guiyom.Widget.Scroll.get_snapshot(h.all);
    before_v := Guiyom.Widget.Scroll.get_snapshot(v.all);
    Clair.Test.Assertions.assert_true(reporter,
      not area.ensure_visible(foreign) and then
      not area.ensure_visible(row, only_if_focused => True) and then
      Guiyom.Widget.Scroll.get_snapshot(h.all) = before_h and then
      Guiyom.Widget.Scroll.get_snapshot(v.all) = before_v,
      "Foreign and no-longer-focused targets preserve both offsets.");
    area.acquire(token); locked := True;
    begin accepted := area.ensure_visible(row);
    exception when Program_Error => rejected := True; end;
    locked := False; Guiyom.Widget.release(token);
    Clair.Test.Assertions.assert_true(reporter, rejected,
      "Ensure-visible rejects a caller-owned LCBS scope before observer delivery.");
    row.arrange((5, 6, 10, 10));
    Clair.Test.Assertions.assert_true(reporter, area.ensure_visible(row) and then
      Guiyom.Widget.Scroll.get_offset(h.all) = 5 and then
      Guiyom.Widget.Scroll.get_offset(v.all) = 6,
      "Reveal excludes the content's already-scrolled origin.");
    cleanup;
  exception
    when primary : others =>
      begin cleanup;
      exception when secondary : others =>
        stop_failed_scroll_fixture(primary, secondary);
      end;
      raise;
  end test_ensure_visible;

  procedure test_ensure_visible_notifications
    (reporter : in out Clair.Test.Reporter.Context)
  is
    area : constant Guiyom.Widget.Scroll_Area.Scroll_Area_Access :=
      Guiyom.Widget.Scroll_Area.create
        (Guiyom.Widget.Scroll_Area.Never, Guiyom.Widget.Scroll_Area.Never);
    owner : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(area);
    root, viewport, v_observer : Guiyom.Widget.Widget_Access := null;
    v_attached : Boolean := False;
    v_notifications : aliased Natural := 0;
    v_before : Natural := 0;
    content : constant Probe_Access := new Probe;
    row : constant Probe_Access := new Probe;
    h, v : Guiyom.Widget.Scroll.Context_Access;
    type Callback_Mode is (Idle, Reenter, Fail, Retire);
    mode : Callback_Mode := Idle;
    callback_count : Natural := 0;
    finalized : aliased Natural := 0;
    off_lock, pair_visible, reentered, accepted, failed : Boolean := False;

    procedure on_layout is
      current : constant Callback_Mode := mode;
    begin
      mode := Idle;
      if current = Idle then return; end if;
      callback_count := callback_count + 1;
      off_lock := not Guiyom.Widget.Tester.
        boundary_owned_by_current_task_for_test(area.all);
      pair_visible := Guiyom.Widget.Scroll.get_offset(h.all) = 170 and then
        Guiyom.Widget.Scroll.get_offset(v.all) = 270;
      case current is
        when Idle => null;
        when Reenter =>
          reentered := area.ensure_visible(Guiyom.Widget.Widget_Access(row),
            only_if_focused => True);
        when Fail => raise Constraint_Error with "ensure-visible observer failure";
        when Retire => Guiyom.Widget.destroy(owner);
      end case;
    end on_layout;

    procedure cleanup is
    begin
      mode := Idle;
      if v_attached then
        Guiyom.Widget.Scroll.detach(v.all, v_observer);
        v_attached := False;
      end if;
      Guiyom.Widget.destroy(v_observer);
      if viewport /= null then
        Guiyom.Widget.release_live(viewport); viewport := null;
      end if;
      Guiyom.Widget.destroy(owner);
      Guiyom.Widget.destroy(root);
    end cleanup;
  begin
    root := Guiyom.Widget.Tester.create_root_endpoint_probe
      (layout_callback => on_layout'Unrestricted_Access);
    root.add_child(owner);
    content.requested_w := 300; content.requested_h := 400;
    row.finalization_count := finalized'Unchecked_Access;
    content.add_child(Guiyom.Widget.Widget_Access(row));
    area.set_content(Guiyom.Widget.Widget_Access(content));
    row.set_focusable(True);
    Guiyom.Widget.Tester.request_root_probe_focus_for_test
      (root, Guiyom.Widget.Widget_Access(row));
    Clair.Test.Assertions.assert_true(reporter,
      not area.ensure_visible(Guiyom.Widget.Widget_Access(row)),
      "Unarranged empty geometry rejects without scrolling.");
    area.measure((horizontal => (0, Guiyom.finite_limit(100)),
                  vertical => (0, Guiyom.finite_limit(100))));
    area.arrange((0, 0, 100, 100));
    row.arrange((250, 350, 20, 20));
    viewport := Guiyom.Widget.Tester.retain_child_for_test(area.all, 1);
    h := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).
      get_horizontal_scroll_context;
    v := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).
      get_vertical_scroll_context;
    Guiyom.Widget.release_live(viewport); viewport := null;
    mode := Reenter;
    accepted := area.ensure_visible(Guiyom.Widget.Widget_Access(row),
      only_if_focused => True);
    Clair.Test.Assertions.assert_true(reporter,
      accepted and then reentered and then off_lock and then pair_visible and then
      callback_count = 1,
      "Focused reveal notifies off LCBS after both axes commit and permits reentry.");

    row.set_visible(False);
    Clair.Test.Assertions.assert_true(reporter,
      not area.ensure_visible(Guiyom.Widget.Widget_Access(row)),
      "Hidden target is not admitted.");
    row.set_visible(True);
    row.arrange((250, 350, 0, 20));
    Clair.Test.Assertions.assert_true(reporter,
      not area.ensure_visible(Guiyom.Widget.Widget_Access(row)),
      "Empty target is not admitted.");
    row.arrange((Guiyom.Coord'Last, 350, 20, 20));
    Clair.Test.Assertions.assert_true(reporter,
      not area.ensure_visible(Guiyom.Widget.Widget_Access(row)),
      "Nonrepresentable target end is rejected without overflow.");
    row.arrange((250, 350, 20, 20));
    Guiyom.Widget.Scroll.set_geometry(h.all, 99, 300);
    Clair.Test.Assertions.assert_true(reporter,
      not area.ensure_visible(Guiyom.Widget.Widget_Access(row)),
      "Mismatched committed viewport and Scroll geometry is rejected.");
    area.arrange((0, 0, 100, 100));

    Guiyom.Widget.Scroll.set_offset(h.all, 0);
    Guiyom.Widget.Scroll.set_offset(v.all, 0);
    v_observer := Guiyom.Widget.Tester.create_root_endpoint_probe
      (layout_invalidation_counter => v_notifications'Access);
    Guiyom.Widget.Scroll.attach(v.all, v_observer); v_attached := True;
    v_before := v_notifications;
    mode := Fail;
    begin
      accepted := area.ensure_visible(Guiyom.Widget.Widget_Access(row));
    exception
      when e : Constraint_Error =>
        failed := Ada.Exceptions.Exception_Message(e) =
          "ensure-visible observer failure";
    end;
    Clair.Test.Assertions.assert_true(reporter, failed and then off_lock and then
      pair_visible and then Guiyom.Widget.Scroll.get_offset(h.all) = 170 and then
      Guiyom.Widget.Scroll.get_offset(v.all) = 270,
      "Observer failure preserves the first exception and committed offset pair.");
    Clair.Test.Assertions.assert_true(reporter,
      v_notifications = v_before + 1,
      "Vertical observers are still notified after horizontal notification fails.");
    Guiyom.Widget.Scroll.detach(v.all, v_observer); v_attached := False;
    Guiyom.Widget.destroy(v_observer);
    Guiyom.Widget.Scroll.set_offset(h.all, 0);
    Guiyom.Widget.Scroll.set_offset(v.all, 0);
    mode := Retire;
    accepted := area.ensure_visible(Guiyom.Widget.Widget_Access(row));
    Ada.Text_IO.Put_Line("ENSURE_VISIBLE_RETIRE accepted=" & Boolean'Image(accepted) &
      " owner_retained=" & Boolean'Image(owner /= null) &
      " finalized=" & Natural'Image(finalized) &
      " callbacks=" & Natural'Image(callback_count) &
      " off_lock=" & Boolean'Image(off_lock) &
      " pair_visible=" & Boolean'Image(pair_visible));
    Clair.Test.Assertions.assert_true(reporter, accepted,
      "Accepted reveal is not rolled back by observer-triggered retirement.");
    Clair.Test.Assertions.assert_true(reporter,
      off_lock and then pair_visible and then callback_count = 3,
      "Retiring observer sees the committed pair outside LCBS exactly once.");
    -- Children retire in reverse order. The horizontal bar still owns an
    -- admitted h-observer ticket, so its Pending detach stops Area teardown
    -- before the viewport/content/row are visited.
    Clair.Test.Assertions.assert_true(reporter, owner /= null and then finalized = 0,
      "In-flight horizontal bar keeps Area Pending before content finalization.");
    Clair.Test.Assertions.assert_true(reporter,
      owner /= null and then not area.ensure_visible(owner),
      "Retiring Area refuses further offset admission.");
    -- The callback's admitted observer flight has now drained. One explicit
    -- retry completes the existing nonblocking Widget destruction protocol.
    Guiyom.Widget.destroy(owner);
    Ada.Text_IO.Put_Line("ENSURE_VISIBLE_RETIRE_SETTLED owner_null=" &
      Boolean'Image(owner = null) & " finalized=" & Natural'Image(finalized));
    Clair.Test.Assertions.assert_true(reporter, owner = null and then finalized = 1,
      "One post-notification destroy retry settles Area ownership without double finalization.");
    cleanup;
  exception
    when primary : others =>
      begin cleanup;
      exception when secondary : others =>
        stop_failed_scroll_fixture(primary, secondary);
      end;
      raise;
  end test_ensure_visible_notifications;

  procedure test_conditional_scroll_offset
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Scroll renames Guiyom.Widget.Scroll;
    package Prepared renames Guiyom.Widget.Scroll.Prepared;
    use type Interfaces.Unsigned_64;
    context : Scroll.Context;
    lease : Scroll.Context_Lease;
    root : Guiyom.Widget.Widget_Access := null;
    token : Guiyom.Widget.Lock_Token;
    locked, attached : Boolean := False;
    expected, altered : Prepared.Observation;
    notifications : Natural := 0;
    off_lock : Boolean := True;
    last_offset : Guiyom.Coord := 0;
    accepted, changed, failed : Boolean := False;

    procedure on_notification is
    begin
      notifications := notifications + 1;
      off_lock := off_lock and then not Guiyom.Widget.Tester.
        boundary_owned_by_current_task_for_test(root.all);
      last_offset := Scroll.get_offset(context);
    end on_notification;

    procedure capture (value : out Prepared.Observation) is
    begin
      root.acquire(token); locked := True;
      value := Prepared.observe(lease);
      locked := False; Guiyom.Widget.release(token);
    end capture;

    procedure commit_current is
    begin
      root.acquire(token); locked := True;
      accepted := Prepared.try_set_offset(lease, expected, 25, changed);
      locked := False; Guiyom.Widget.release(token);
    end commit_current;

    procedure reject_stale (value : Prepared.Observation; reason : String) is
      before : constant Scroll.Snapshot := Scroll.get_snapshot(context);
      count : constant Natural := notifications;
    begin
      root.acquire(token); locked := True;
      accepted := Prepared.try_set_offset(lease, value, 25, changed);
      locked := False; Guiyom.Widget.release(token);
      Clair.Test.Assertions.assert_true(reporter,
        not accepted and then not changed and then
        Scroll.get_snapshot(context) = before and then notifications = count,
        reason);
    end reject_stale;

    procedure cleanup is
    begin
      if locked then locked := False; Guiyom.Widget.release(token); end if;
      if attached then
        Scroll.detach(context, root); attached := False;
      end if;
      Scroll.release(lease);
      Guiyom.Widget.destroy(root);
    end cleanup;
  begin
    root := Guiyom.Widget.Tester.create_root_endpoint_probe
      (layout_callback => on_notification'Unrestricted_Access);
    Scroll.set_geometry(context, 100, 400);
    Scroll.acquire(context, lease);
    Scroll.attach(context, root); attached := True;
    capture(expected);
    Scroll.set_offset(context, 10);
    Scroll.set_offset(context, 0);
    Clair.Test.Assertions.assert_true(reporter,
      Scroll.get_snapshot(context) = expected.value,
      "Conditional offset ABA fixture restores the exact prior snapshot value.");
    reject_stale(expected, "Offset ABA rejects an old revision without mutation or notification.");

    capture(expected);
    Scroll.set_geometry(context, 100, 500);
    reject_stale(expected, "Changed range rejects a stale offset observation.");
    capture(expected);
    Scroll.set_line_step(context, 41);
    reject_stale(expected, "Changed line step rejects a stale offset observation.");
    capture(expected);
    altered := expected;
    altered.value.offset := altered.value.offset + 1;
    reject_stale(altered, "Matching revision with a mismatched snapshot is not admission.");
    altered := expected;
    altered.revision := altered.revision - 1;
    reject_stale(altered, "Matching snapshot with a mismatched revision is not admission.");

    declare count : constant Natural := notifications; begin
      commit_current;
      Clair.Test.Assertions.assert_true(reporter,
        accepted and then changed and then Scroll.get_offset(context) = 25 and then
        notifications = count,
        "Fresh conditional offset commit changes state without invoking observers.");
      Prepared.notify(lease);
      Clair.Test.Assertions.assert_true(reporter,
        notifications = count + 1 and then off_lock and then last_offset = 25,
        "Explicit off-LCBS notification observes the committed offset and permits state observation.");
      capture(expected);
      commit_current;
      Clair.Test.Assertions.assert_true(reporter,
        accepted and then not changed and then notifications = count + 1,
        "Fresh unchanged offset is accepted without a notification obligation.");
    end;

    Scroll.detach(context, root); attached := False;
    Scroll.release(lease);
    Guiyom.Widget.Scroll.Tester.set_change_revision_for_test
      (context, Interfaces.Unsigned_64'Last);
    Scroll.acquire(context, lease);
    capture(expected);
    root.acquire(token); locked := True;
    begin
      accepted := Prepared.try_set_offset(lease, expected, 26, changed);
    exception when Program_Error => failed := True; end;
    locked := False; Guiyom.Widget.release(token);
    Clair.Test.Assertions.assert_true(reporter,
      failed and then Scroll.get_offset(context) = 25,
      "Saturated conditional offset revision fails before mutating the state.");
    root.acquire(token); locked := True;
    accepted := Prepared.try_set_offset(lease, expected, 25, changed);
    locked := False; Guiyom.Widget.release(token);
    Clair.Test.Assertions.assert_true(reporter, accepted and then not changed,
      "An unchanged conditional offset remains admissible at the final revision.");
    cleanup;
  exception
    when primary : others =>
      begin cleanup;
      exception when secondary : others =>
        stop_failed_scroll_fixture(primary, secondary);
      end;
      raise;
  end test_conditional_scroll_offset;

  procedure test_scroll_bar_notification_lifetime
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Observer_Mode is (Throw_Only, Destroy_Only, Destroy_Then_Throw);
    use type Guiyom.Widget.Scroll.Close_Result;
  begin
    for mode in Observer_Mode loop
      declare
        context : aliased Guiyom.Widget.Scroll.Context;
        root, bar_owner : Guiyom.Widget.Widget_Access := null;
        scrollbar : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
        armed, raised, off_lock, committed, pending_owner : Boolean := False;
        calls : Natural := 0;
        closed : Guiyom.Widget.Scroll.Close_Result;
        press : aliased constant Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Button_Press,
           button => (which => Guiyom.Events.Left, x => 8, y => 197, others => <>),
           others => <>);

        procedure on_layout is
        begin
          if not armed then return; end if;
          armed := False;
          calls := calls + 1;
          off_lock := not Guiyom.Widget.Tester.
            boundary_owned_by_current_task_for_test(root.all);
          committed := Guiyom.Widget.Scroll.get_offset(context) = 40;
          if mode /= Throw_Only then
            Guiyom.Widget.destroy(bar_owner);
            pending_owner := bar_owner /= null;
          end if;
          if mode /= Destroy_Only then
            raise Constraint_Error with "Scroll Bar observer failure";
          end if;
        end on_layout;

        procedure cleanup is
        begin
          armed := False;
          Guiyom.Widget.destroy(bar_owner);
          Guiyom.Widget.destroy(root);
        end cleanup;
      begin
        Guiyom.Widget.Scroll.set_geometry(context, 100, 400);
        root := Guiyom.Widget.Tester.create_root_endpoint_probe
          (layout_callback => on_layout'Unrestricted_Access,
           temporal_admission => True);
        scrollbar := Guiyom.Widget.Scroll_Bar.create
          (Guiyom.Widget.Scroll_Bar.Vertical, context'Unchecked_Access);
        bar_owner := Guiyom.Widget.Widget_Access(scrollbar);
        root.add_child(bar_owner);
        scrollbar.arrange((0, 0, 16, 200));
        armed := True;
        begin
          -- Exercise the complete production handler, including its
          -- post-notification pointer/lease revalidation, not only the helper.
          scrollbar.dispatch_event(press.kind, press'Access);
        exception
          when e : Constraint_Error =>
            if Ada.Exceptions.Exception_Message(e) /=
              "Scroll Bar observer failure"
            then
              raise;
            end if;
            raised := True;
        end;
        -- Do not inspect the supplying Bar after observer-triggered retirement.
        Clair.Test.Assertions.assert_true(reporter,
          calls = 1 and then off_lock and then committed and then
          Guiyom.Widget.Scroll.get_offset(context) = 40 and then
          raised = (mode /= Destroy_Only),
          "Actual Bar observer preserves committed offset and primary failure: " &
            Observer_Mode'Image(mode));
        if mode /= Throw_Only then
          Clair.Test.Assertions.assert_true(reporter, pending_owner,
            "Bar observer destruction retains its in-flight Pending owner.");
        end if;
        -- The notification ticket and event dispatch hold have now drained.
        Guiyom.Widget.destroy(bar_owner);
        Clair.Test.Assertions.assert_true(reporter, bar_owner = null,
          "One post-notification destroy settles the supplying Bar.");
        Guiyom.Widget.Scroll.close_observers(context, closed);
        Clair.Test.Assertions.assert_true(reporter,
          closed = Guiyom.Widget.Scroll.Completed,
          "Bar retirement leaves no in-flight Scroll observer.");
        cleanup;
      exception
        when primary : others =>
          begin cleanup;
          exception when secondary : others =>
            stop_failed_scroll_fixture(primary, secondary);
          end;
          raise;
      end;
    end loop;
  end test_scroll_bar_notification_lifetime;

  procedure test_scroll_bar_conditional_commit
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Bar renames Guiyom.Widget.Scroll_Bar;
    package Tester renames Guiyom.Widget.Scroll_Bar.Tester;
    use type Tester.Commit_Interaction;
    use type Tester.Commit_Mutation;
  begin
    for interaction in Tester.Commit_Interaction loop
      for mutation in Tester.Commit_Mutation loop
        declare
          context : aliased Guiyom.Widget.Scroll.Context;
          notifications : aliased Natural := 0;
          root : Guiyom.Widget.Widget_Access := null;
          bar_owner : Guiyom.Widget.Widget_Access := null;
          scrollbar : Bar.Scroll_Bar_Access := null;
          adopted : Boolean := False;
          accepted, current : Boolean;
          before, after : Guiyom.Coord;
          initial_notifications : constant Natural :=
            (if interaction = Tester.Drag_Interaction then 0 else 1);
          procedure cleanup is
          begin
            if not adopted then Guiyom.Widget.destroy(bar_owner); end if;
            Guiyom.Widget.destroy(root);
          end cleanup;
        begin
          Guiyom.Widget.Scroll.set_geometry(context, 100, 400);
          root := Guiyom.Widget.Tester.create_root_endpoint_probe
            (layout_invalidation_counter => notifications'Access,
             temporal_admission => True);
          scrollbar := Bar.create(Bar.Vertical, context'Unchecked_Access);
          bar_owner := Guiyom.Widget.Widget_Access(scrollbar);
          root.add_child(bar_owner); adopted := True;
          scrollbar.arrange((0, 0, 16, 200));
          notifications := 0;
          Tester.exercise_conditional_commit_for_test
            (scrollbar.all, interaction, mutation, accepted, current, before, after);
          if mutation = Tester.Keep_Current then
            Clair.Test.Assertions.assert_true(reporter,
              current and then accepted and then after = before + 5 and then
              notifications = initial_notifications + 1,
              "Fresh production Scroll Bar commit admits and notifies for " &
                Tester.Commit_Interaction'Image(interaction));
          else
            Clair.Test.Assertions.assert_true(reporter,
              not accepted and then after = before and then
              notifications = initial_notifications and then
              (if mutation = Tester.Retire_Claim then not current else current),
              "Production Scroll Bar commit rejects " & Tester.Commit_Mutation'Image(mutation) &
                " without offset/notification for " & Tester.Commit_Interaction'Image(interaction));
          end if;
          cleanup;
        exception
          when primary : others =>
            begin cleanup;
            exception when secondary : others =>
              stop_failed_scroll_fixture(primary, secondary);
            end;
            raise;
        end;
      end loop;
    end loop;
  end test_scroll_bar_conditional_commit;

  procedure test_pair_offset_preflight
    (reporter : in out Clair.Test.Reporter.Context)
  is
    h, v : Guiyom.Widget.Scroll.Context;
    root : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access'(new Probe);
    token : Guiyom.Widget.Lock_Token;
    guard : Guiyom.Widget.Scroll.Prepared.Pair_Guard;
    locked, guarded, rejected : Boolean := False;
    hc, vc : Boolean;
  begin
    Guiyom.Widget.Scroll.set_geometry(h, 100, 400);
    Guiyom.Widget.Scroll.set_geometry(v, 100, 400);
    Guiyom.Widget.Scroll.Tester.set_change_revision_for_test(v, Interfaces.Unsigned_64'Last);
    root.acquire(token); locked := True;
    Guiyom.Widget.Scroll.Prepared.acquire_pair(h, v, guard); guarded := True;
    begin
      Guiyom.Widget.Scroll.Prepared.set_offset_pair(guard, 25, 35, hc, vc);
    exception when Program_Error => rejected := True; end;
    guarded := False; Guiyom.Widget.Scroll.Prepared.release_pair(guard);
    locked := False; Guiyom.Widget.release(token);
    Clair.Test.Assertions.assert_true(reporter, rejected and then
      Guiyom.Widget.Scroll.get_offset(h) = 0 and then
      Guiyom.Widget.Scroll.get_offset(v) = 0,
      "A saturated second axis rejects the complete offset pair before mutation.");
    Guiyom.Widget.Scroll.Tester.set_change_revision_for_test(v, 2);
    Guiyom.Widget.destroy(root);
  exception
    when primary : others =>
      begin
        if guarded then Guiyom.Widget.Scroll.Prepared.release_pair(guard); end if;
        if locked then Guiyom.Widget.release(token); end if;
        Guiyom.Widget.Scroll.Tester.set_change_revision_for_test(v, 2);
        Guiyom.Widget.destroy(root);
      exception when secondary : others =>
        stop_failed_scroll_fixture(primary, secondary);
      end;
      raise;
  end test_pair_offset_preflight;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area layout-owned Automatic bar visibility",
       test_layout_owned_bar_visibility'Access);
    Clair.Test.Reporter.run_scenario(reporter, "Scroll Area nested page boundary",
      test_page_nested_boundary'Access);
    Clair.Test.Reporter.run_scenario(reporter, "Scroll Area qualified page movement",
      test_qualified_page_scroll'Access);
    Clair.Test.Reporter.run_scenario(reporter, "Scroll Area qualified ensure-visible", test_ensure_visible'Access);
    Clair.Test.Reporter.run_scenario(reporter, "Scroll Area reveal notification lifetime",
      test_ensure_visible_notifications'Access);
    Clair.Test.Reporter.run_scenario(reporter, "Scroll conditional offset admission",
      test_conditional_scroll_offset'Access);
    Clair.Test.Reporter.run_scenario(reporter, "Scroll Bar actual notification lifetime",
      test_scroll_bar_notification_lifetime'Access);
    Clair.Test.Reporter.run_scenario(reporter, "Scroll Bar conditional claim commit",
      test_scroll_bar_conditional_commit'Access);
    Clair.Test.Reporter.run_scenario(reporter, "Scroll pair offset preflight", test_pair_offset_preflight'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area automatic bounded layout", test_automatic'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area visibility pairs", test_policies'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area one-child and measurement rollback",
       test_single_child_and_failed_measure'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area forced/long-lived ownership",
       test_forced_and_repeated_lifetimes'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area spacing/theme/auto-hide",
       test_spacing_theme_and_short_content'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area post-commit content adoption failure",
       test_failed_adoption_after_commit'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area construction fault/ownership matrix",
       test_factory_failure_retains_no_live_widgets'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area post-commit callback vs parent teardown",
       test_inflight_content_teardown'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area concurrent content/policy/parent teardown",
       test_parallel_content_policy_and_destroy'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area Destroying pre-admission rejection",
       test_retiring_area_rejects_new_mutations'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area direct internal Viewport retirement",
       test_direct_viewport_retirement'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area direct Area/Viewport concurrent retirement",
       test_direct_area_or_viewport_race'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area direct horizontal/vertical Bar retirement",
       test_direct_scroll_bar_retirement'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area post-commit detach failure/resume",
       test_interrupted_viewport_detach_after_commit'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area direct child pre/post finalize retry",
       test_interrupted_component_finalization'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area post-logical-finalization reclaim retry",
       test_interrupted_after_content_commit'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area pre-commit internal child ownership rollback",
       test_precommit_owned_component_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area parent after pre-commit child failure",
       test_parent_after_failed_child_precommit'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area concurrent parent/child pre-commit recovery",
       test_parent_and_child_retry_concurrently'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area nested Root/Area/child pre-commit cleanup",
       test_nested_root_retirement_after_failed_child'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area independent Session resource-pressure soak",
       test_two_session_sustained_resource_pressure'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area no-stable-candidate Window layout recovery",
       test_unstable_candidate_preserves_committed_state'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Scroll Area Window wheel/hold/page/drag and concealment",
       test_window_routed_scroll_bar_input'access);
  end run;
end Tests.Scroll_Area;

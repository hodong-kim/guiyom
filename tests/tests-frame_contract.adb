-- ============================================================================
-- tests-frame_contract.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with GNAT.OS_Lib;
with System;
with System.Address_To_Access_Conversions;
with Clair.Status;
with Guiyom.Renderer;
with Guiyom.Renderer.Skia;
with Guiyom.Renderer.Skia.Tester;
with Skia.Paint;
with Guiyom.Renderer_Factory;
with Guiyom.Rendering_Profile;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Interfaces;
with Guiyom.C;
with Guiyom.Adapters;
with Guiyom.Events;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.List_View;
with Guiyom.Widget.Scroll;
with Guiyom.Widget.Scroll_Bar;
with Guiyom.Render_Commands;
with Guiyom.Theme;
with Guiyom.Widget;
with Guiyom.Widget.Frame;
with Guiyom.Widget.Button;
with Guiyom.Widget.Scroll_Viewport;
with Guiyom.Widget.Frame.Tester;
with Guiyom.Widget.Tester;
with Guiyom.Widget_Address_Testing;

package body Tests.Frame_Contract is

  use type Guiyom.Coord;
  use type Interfaces.Unsigned_32;
  use type Interfaces.Integer_64;
  use type Skia.Paint.Cap;
  use type Clair.Status.Code;
  use type Guiyom.Renderer.Renderer_Access;
  use type Guiyom.Size;
  use type Guiyom.Measure_Result;
  use type Guiyom.Rect;
  use type Guiyom.Limit_Kind;
  use type Guiyom.Extent_Limit;
  use type Guiyom.Color_RGBA;
  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Widget.Widget_Access;

  UNBOUNDED : constant Guiyom.Measure_Constraints :=
    (horizontal => (0, Guiyom.unbounded_limit),
     vertical => (0, Guiyom.unbounded_limit));

  type Probe is new Guiyom.Widget.Object with record
    measured : Guiyom.Measure_Constraints := UNBOUNDED;
    result : Guiyom.Measure_Result :=
      (minimum => (3, 2), preferred => (7, 5));
    arrangements : Natural := 0;
  end record;
  type Probe_Access is access all Probe'class;

  overriding function on_measure
    (self : in out Probe; constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result;

  overriding procedure on_arrange
    (self : in out Probe; allocated_rect : Guiyom.Rect);

  overriding procedure on_draw
    (self : in out Probe; batch : in out Guiyom.Render_Commands.Batch);

  overriding function on_measure
    (self : in out Probe; constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result is
  begin
    self.measured := constraints;
    return self.result;
  end on_measure;

  overriding procedure on_arrange
    (self : in out Probe; allocated_rect : Guiyom.Rect)
  is
    pragma unreferenced (allocated_rect);
  begin
    self.arrangements := self.arrangements + 1;
  end on_arrange;

  overriding procedure on_draw
    (self : in out Probe; batch : in out Guiyom.Render_Commands.Batch)
  is
    pragma unreferenced (self);
  begin
    -- Deliberate ordinary child paint overflow, like an outside focus ring.
    batch.commands.append (Guiyom.Render_Commands.Command'
      (action => Guiyom.Render_Commands.Rect,
       rx => -3, ry => -3, rw => 5, rh => 5,
       r_fill_color => (255, 0, 0, 255),
       r_border_color => (255, 0, 0, 255), r_border_width => 0));
  end on_draw;

  procedure test_measure (reporter : in out Clair.Test.Reporter.Context)
  is
    frame : constant Guiyom.Widget.Frame.Frame_Access := Guiyom.Widget.Frame.create;
    owner : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(frame);
    child : constant Probe_Access := new Probe;
    finite : constant Guiyom.Measure_Constraints :=
      (horizontal => (4, Guiyom.finite_limit (13)),
       vertical => (2, Guiyom.finite_limit (11)));
  begin
    frame.measure (UNBOUNDED);
    Clair.Test.Assertions.assert_true (reporter,
      frame.get_measure_result.preferred = (2, 2) and not frame.is_focusable,
      "Empty Frame measures only its Theme border and is nonfocusable.");
    frame.add_child (Guiyom.Widget.Widget_Access(child));
    frame.measure (finite);
    Clair.Test.Assertions.assert_true (reporter,
      child.measured.horizontal.maximum.value = 11 and
      child.measured.vertical.maximum.value = 9 and
      frame.get_measure_result.minimum = (5, 4) and
      frame.get_measure_result.preferred = (9, 7),
      "Frame subtracts finite border constraints and adds inset exactly once.");
    for extent in Guiyom.Extent range 0 .. 1 loop
      frame.measure
        ((horizontal => (0, Guiyom.finite_limit (extent)),
          vertical => (0, Guiyom.finite_limit (extent))));
      Clair.Test.Assertions.assert_true (reporter,
        child.measured.horizontal.maximum = Guiyom.finite_limit (0) and
        child.measured.vertical.maximum = Guiyom.finite_limit (0) and
        frame.get_measure_result.preferred = (extent, extent),
        "Finite zero/tiny constraints remain finite and clamp the outer result.");
    end loop;
    frame.measure (UNBOUNDED);
    Clair.Test.Assertions.assert_true (reporter,
      child.measured.horizontal.maximum.kind = Guiyom.Unbounded and
      child.measured.vertical.maximum.kind = Guiyom.Unbounded,
      "Frame preserves explicit unbounded axes.");
    child.set_visible (False);
    frame.measure (UNBOUNDED);
    frame.arrange ((0, 0, 13, 11));
    Clair.Test.Assertions.assert_true (reporter,
      frame.get_measure_result.preferred = (2, 2) and child.arrangements = 0,
      "Hidden child does not contribute measurement or receive arrangement.");
    child.set_visible (True);
    child.result := (minimum => (0, 0),
                    preferred => (Guiyom.Extent'last, Guiyom.Extent'last));
    frame.measure (UNBOUNDED);
    Clair.Test.Assertions.assert_true (reporter,
      frame.get_measure_result.preferred =
        (Guiyom.Extent'last, Guiyom.Extent'last),
      "Valid maximum measurement aggregates saturate without overflow.");
    Guiyom.Widget.destroy (owner);
  exception
    when others =>
      Guiyom.Widget.destroy (owner);
      raise;
  end test_measure;

  procedure test_geometry_and_snapshot
    (reporter : in out Clair.Test.Reporter.Context)
  is
    definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe;
    frame : constant Guiyom.Widget.Frame.Frame_Access := Guiyom.Widget.Frame.create;
    child : constant Probe_Access := new Probe;
    batch : Guiyom.Render_Commands.Batch;
    saved : Guiyom.Render_Commands.Batch;
    type Extents is array (Positive range <>) of Guiyom.Extent;
    widths : constant Extents := [0, 1, 2, 3, 13, Guiyom.Extent'last];
    borders : constant Extents := [0, 1, 2, 7, Guiyom.Extent'last];
    radii : constant Extents := [0, 3, 8, Guiyom.Extent'last];
    rect_count : Natural;
    clip_count : Natural;

  begin
    root.add_child (Guiyom.Widget.Widget_Access(frame));
    frame.add_child (Guiyom.Widget.Widget_Access(child));
    for radius of radii loop
      definition.metrics.control_corner_radius := radius;
      for border of borders loop
        definition.metrics.control_border_width := border;
        Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
        for width of widths loop
          for height of widths loop
            declare
              left : constant Guiyom.Extent := Guiyom.Extent'min (border, width);
              top : constant Guiyom.Extent := Guiyom.Extent'min (border, height);
              right : constant Guiyom.Extent := Guiyom.Extent'min (border, width - left);
              bottom : constant Guiyom.Extent := Guiyom.Extent'min (border, height - top);
            begin
              frame.arrange ((0, 0, width, height));
              Clair.Test.Assertions.assert_true (reporter,
                child.get_geometry = (left, top, width - left - right,
                                     height - top - bottom),
                "Zero, tiny, odd and maximum allocations remain nonnegative.");
              batch.commands.clear;
              frame.draw (batch);
              rect_count := 0;
              clip_count := 0;

              for command of batch.commands loop
                if command.action = Guiyom.Render_Commands.Clip_Rect then
                  clip_count := clip_count + 1;
                elsif command.action = Guiyom.Render_Commands.Inset_Round_Rect then
                  rect_count := rect_count + 1;
                  Clair.Test.Assertions.assert_true (reporter,
                    command.rrx = 0 and command.rry = 0 and
                    command.rrw = width and command.rrh = height and
                    command.rr_radius = Guiyom.Extent'min
                      (radius, Guiyom.Extent'min (width, height) / 2) and
                    command.rr_fill_color = Guiyom.COLOR_TRANSPARENT and
                    command.rr_border_width = border and
                    command.rr_border_color = definition.palette.border,
                    "One immutable inside contour carries exact allocation and Theme values.");
                end if;
              end loop;
              Clair.Test.Assertions.assert_true (reporter,
                clip_count = 0 and rect_count <= 1 and
                (if border = 0 or width = 0 or height = 0 then rect_count = 0
                 else rect_count > 0),
                "Frame adds no clip; zero border/area draws no decoration.");
            end;
          end loop;
        end loop;
      end loop;
    end loop;
    definition.metrics.control_corner_radius := 3;
    definition.metrics.control_border_width := 1;
    definition.palette.border := (20, 30, 40, 128);
    Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
    frame.arrange ((0, 0, 17, 15));
    frame.draw (saved);
    definition.metrics.control_corner_radius := 8;
    definition.palette.border := (80, 70, 60, 255);
    Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
    Guiyom.Widget.destroy (root);
    Clair.Test.Assertions.assert_true (reporter,
      saved.commands.first_element.rr_border_color = (20, 30, 40, 128) and
      saved.commands.first_element.rr_radius = 3,
      "Published decoration values survive Theme replacement and tree destruction.");
  exception
    when others =>
      Guiyom.Widget.destroy (root);
      raise;
  end test_geometry_and_snapshot;

  procedure test_structure_and_cleanup
    (reporter : in out Clair.Test.Reporter.Context)
  is
    frame : constant Guiyom.Widget.Frame.Frame_Access := Guiyom.Widget.Frame.create;
    owner : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(frame);
    other : Guiyom.Widget.Widget_Access := new Probe;
    first_count : aliased Natural := 0;
    second_count : aliased Natural := 0;
    first : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (first_count'unchecked_access);
    second : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (second_count'unchecked_access);
    rejected : Boolean := False;
  begin
    frame.add_child (first);
    frame.add_child (first);
    other.add_child (second);
    begin
      frame.add_child (second);
    exception
      when Program_Error => rejected := True;
    end;
    Clair.Test.Assertions.assert_true (reporter,
      rejected and Guiyom.Widget.Tester.has_child_for_test (other.all, second) and
      Guiyom.Widget.Tester.child_count_for_test (frame.all) = 1,
      "Occupied Frame rejects before changing old ownership; equal attach is no-op.");
    frame.remove_child (first);
    other.add_child (first);
    frame.add_child (second);
    frame.finalize;
    frame.finalize;
    Clair.Test.Assertions.assert_true (reporter, second_count = 1,
      "Ordinary lifecycle finalizes the owned child exactly once.");
    Guiyom.Widget.destroy (owner);
    Guiyom.Widget.destroy (other);
    Clair.Test.Assertions.assert_true (reporter, first_count = 1 and second_count = 1,
      "Detach/reparent leaves exactly one destruction owner.");
  exception
    when others =>
      Guiyom.Widget.destroy (owner);
      Guiyom.Widget.destroy (other);
      raise;
  end test_structure_and_cleanup;

  procedure test_staged_attachment_rejection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    frame : constant Guiyom.Widget.Frame.Frame_Access := Guiyom.Widget.Frame.create;
    owner : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(frame);
    count : aliased Natural := 0;
    competitor : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (count'unchecked_access);
    incoming : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Frame.Tester.create_attachment_probe (owner, competitor);
    rejected : Boolean := False;
  begin
    begin
      frame.add_child (incoming);
    exception
      when Program_Error => rejected := True;
    end;
    Clair.Test.Assertions.assert_true (reporter,
      rejected and Guiyom.Widget.Tester.child_count_for_test (frame.all) = 1 and
      Guiyom.Widget.Tester.has_child_for_test (frame.all, competitor) and
      not Guiyom.Widget.Tester.has_child_for_test (frame.all, incoming),
      "Commit-time rejection rolls back only the staged incoming append.");
    Guiyom.Widget.destroy (incoming);
    Guiyom.Widget.destroy (owner);
    Clair.Test.Assertions.assert_true (reporter, count = 1,
      "Failed staged attachment leaves one valid owner for each widget.");
  exception
    when others =>
      Guiyom.Widget.destroy (incoming);
      Guiyom.Widget.destroy (owner);
      raise;
  end test_staged_attachment_rejection;

  procedure test_interrupted_cleanup
    (reporter : in out Clair.Test.Reporter.Context)
  is
    frame : constant Guiyom.Widget.Frame.Frame_Access := Guiyom.Widget.Frame.create;
    owner : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(frame);
    pre_count : aliased Natural := 0;
    post_count : aliased Natural := 0;
    rejected : Boolean := False;
  begin
    frame.add_child (Guiyom.Widget.Tester.create_retrying_finalize_probe
      (pre_count'unchecked_access, post_count'unchecked_access, True, False));
    begin
      Guiyom.Widget.destroy (owner);
    exception
      when Program_Error => rejected := True;
    end;
    Clair.Test.Assertions.assert_true (reporter, rejected and owner /= null,
      "Child teardown failure preserves Frame ownership for retry.");
    Guiyom.Widget.destroy (owner);
    Clair.Test.Assertions.assert_true (reporter,
      owner = null and pre_count = 2 and post_count = 1,
      "Retry resumes unfinished child cleanup without a parallel lifecycle.");
  exception
    when others =>
      Guiyom.Widget.destroy (owner);
      raise;
  end test_interrupted_cleanup;

  procedure test_c_constructor
    (reporter : in out Clair.Test.Reporter.Context)
  is
    handle : constant Guiyom.C.Widget := Guiyom.C.widget_frame_create;
    owner : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access
        (Guiyom.Widget_Address_Testing.to_widget (System.Address(handle)));
  begin
    Clair.Test.Assertions.assert_true (reporter,
      owner /= null and then owner.all in Guiyom.Widget.Frame.Object'class,
      "C constructor publishes the same generic Frame.");
    Guiyom.Widget.destroy (owner);
  end test_c_constructor;

  procedure test_theme_reparent_scale_and_focus
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first_theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    second_theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    first : Guiyom.Widget.Widget_Access;
    second : Guiyom.Widget.Widget_Access;
    frame : constant Guiyom.Widget.Frame.Frame_Access := Guiyom.Widget.Frame.create;
    child : constant Probe_Access := new Probe;
    batch : Guiyom.Render_Commands.Batch;
  begin
    first_theme.metrics.control_border_width := 0;
    second_theme.metrics.control_border_width := 3;
    second_theme.metrics.control_corner_radius := 5;
    first := Guiyom.Widget.Tester.create_root_endpoint_probe (theme => first_theme);
    second := Guiyom.Widget.Tester.create_root_endpoint_probe (theme => second_theme);
    frame.add_child (Guiyom.Widget.Widget_Access(child));
    first.add_child (Guiyom.Widget.Widget_Access(frame));
    frame.measure (UNBOUNDED);
    Clair.Test.Assertions.assert_true (reporter,
      frame.get_measure_result = child.get_measure_result,
      "Zero border is an identity for intrinsic measurement.");
    second.add_child (Guiyom.Widget.Widget_Access(frame));
    for scale in 1 .. 3 loop
      Guiyom.Widget.Tester.set_root_scales_for_test (second,
        (display_scale => (Interfaces.Integer_64(scale), 1),
         text_scale_factor => (1, 1),
         font_scale => (Interfaces.Integer_64(scale), 1)));
      frame.measure (UNBOUNDED);
      frame.arrange ((0, 0, 31, 23));
      Clair.Test.Assertions.assert_true (reporter,
        frame.get_measure_result.preferred = (13, 11) and
        child.get_geometry = (3, 3, 25, 17),
        "Reparent observes new Theme; display scale does not multiply logical inset.");
      batch.commands.clear;
      frame.draw (batch);
      Clair.Test.Assertions.assert_true (reporter,
        batch.commands.first_element.action =
          Guiyom.Render_Commands.Inset_Round_Rect and then
        batch.commands.first_element.rr_radius = 5,
        "Reparent observes Theme radius without multiplying logical display scale.");
    end loop;
    Guiyom.Widget.destroy (first);
    Guiyom.Widget.destroy (second);
    batch.commands.clear;

    declare
      focus_frame : constant Guiyom.Widget.Frame.Frame_Access :=
        Guiyom.Widget.Frame.create;
      owner : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(focus_frame);
      button : constant Guiyom.Widget.Button.Button_Access :=
        Guiyom.Widget.Button.create ("Focus");
      viewport : constant Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access :=
        Guiyom.Widget.Scroll_Viewport.create
          (Guiyom.Widget.Scroll_Viewport.Constrained,
           Guiyom.Widget.Scroll_Viewport.Constrained);
      viewport_owner : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access(viewport);
      focus_event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Focus_In, others => <>);
      clips : Natural := 0;
      rings : Natural := 0;
    begin
      focus_frame.add_child (Guiyom.Widget.Widget_Access(button));
      focus_frame.arrange ((0, 0, 98, 38));
      button.on_focus_in (focus_event'access);
      Guiyom.Widget.Tester.set_focus_visible_for_test (button.all, True);
      focus_frame.draw (batch);
      for command of batch.commands loop
        if command.action = Guiyom.Render_Commands.Clip_Rect then
          clips := clips + 1;
        elsif command.action = Guiyom.Render_Commands.Round_Rect_Corners and then
          command.rrc_border_color = first_theme.palette.focus_ring
        then
          rings := rings + 1;
          Clair.Test.Assertions.assert_true (reporter,
            command.rrcx < 0 and command.rrcy < 0 and clips = 0,
            "Child focus ring remains outside its allocation.");
        end if;
      end loop;
      Clair.Test.Assertions.assert_true (reporter, rings = 1 and clips = 1,
        "Frame preserves real Button focus overflow without an implicit clip.");
      viewport.add_child (owner);
      owner := null;
      viewport.measure
        ((horizontal => (0, Guiyom.finite_limit (98)),
          vertical => (0, Guiyom.finite_limit (38))));
      viewport.arrange ((0, 0, 98, 38));
      batch.commands.clear;
      viewport.draw (batch);
      clips := 0;
      for command of batch.commands loop
        if command.action = Guiyom.Render_Commands.Clip_Rect then
          clips := clips + 1;
        end if;
      end loop;
      Clair.Test.Assertions.assert_true (reporter, clips = 2,
        "An explicit ancestor viewport still owns its clipping boundary.");
      Guiyom.Widget.destroy (viewport_owner);
    exception
      when others =>
        Guiyom.Widget.destroy (owner);
        Guiyom.Widget.destroy (viewport_owner);
        raise;
    end;
  exception
    when others =>
      Guiyom.Widget.destroy (first);
      Guiyom.Widget.destroy (second);
      raise;
  end test_theme_reparent_scale_and_focus;

  type Static_Adapter is new Guiyom.Adapters.List_Adapter with record
    item_count : Natural := 100_000;
  end record;

  overriding procedure retain (self : in out Static_Adapter) is null;
  overriding procedure release (self : in out Static_Adapter) is null;
  overriding function get_item_count (self : Static_Adapter) return Natural;
  overriding function create_widget (self : Static_Adapter)
  return Guiyom.Widget.Widget_Access;
  overriding procedure bind_widget
    (self : Static_Adapter; widget : Guiyom.Widget.Widget_Access;
     index : Positive) is null;

  overriding function get_item_count (self : Static_Adapter) return Natural is
  begin
    return self.item_count;
  end get_item_count;

  overriding function create_widget (self : Static_Adapter)
  return Guiyom.Widget.Widget_Access
  is
    pragma unreferenced (self);
  begin
    return new Probe;
  end create_widget;

  procedure test_scroll_composition
    (reporter : in out Clair.Test.Reporter.Context)
  is
    model : aliased Static_Adapter;
  begin
    for list_first in Boolean loop
      declare
        frame : constant Guiyom.Widget.Frame.Frame_Access := Guiyom.Widget.Frame.create;
        owner : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(frame);
        row : constant Guiyom.Widget.Layout.Row.Row_Access :=
          Guiyom.Widget.Layout.Row.create;
        list : constant Guiyom.Widget.List_View.List_View_Access :=
          Guiyom.Widget.List_View.create (model'unchecked_access, 20);
        bar : constant Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access :=
          Guiyom.Widget.Scroll_Bar.create
            (Guiyom.Widget.Scroll_Bar.Vertical, list.get_vertical_scroll_context);
        list_owner : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(list);
        bar_owner : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(bar);
        batch : Guiyom.Render_Commands.Batch;
        wheel : aliased Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Wheel,
           wheel => (unit => Guiyom.Events.Scroll_Lines,
                     x => 0, y => 0, delta_x => 0, delta_y => 1),
           others => <>);
        state : Guiyom.Widget.Scroll.Snapshot;
        press : aliased Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Button_Press,
           button => (x => 0, y => 61, which => Guiyom.Events.Left, others => <>),
           others => <>);
        release : aliased Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Button_Release,
           button => (x => 0, y => 61, which => Guiyom.Events.Left, others => <>),
           others => <>);
        motion : aliased Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Motion, motion => (0, 90), others => <>);
      begin
        row.add_child (list_owner);
        row.set_child_grow_weight (list_owner, 1);
        row.add_child (bar_owner);
        frame.add_child (Guiyom.Widget.Widget_Access(row));
        frame.measure
          ((horizontal => (0, Guiyom.finite_limit (202)),
            vertical => (0, Guiyom.finite_limit (122))));
        frame.arrange ((0, 0, 202, 122));
        state := list.get_vertical_scroll_context.get_snapshot;
        Clair.Test.Assertions.assert_true (reporter,
          list.get_geometry.height = 120 and state.viewport_extent = 120 and
          state.content_extent = 2_000_000 and
          Guiyom.Widget.Tester.child_count_for_test (list.all) <= 8,
          "Generic framed composite preserves finite viewport and bounded row pool.");
        list.on_mouse_wheel (wheel'access);
        Clair.Test.Assertions.assert_true (reporter,
          list.get_vertical_scroll_context.get_offset = 60,
          "List wheel retains its existing row policy within Frame.");
        bar.on_mouse_wheel (wheel'access);
        Clair.Test.Assertions.assert_true (reporter,
          list.get_vertical_scroll_context.get_offset = 80,
          "Sibling bar moves the same leased context.");
        press.button.x := bar.get_geometry.x + 1 + bar.get_geometry.width / 2;
        release.button.x := press.button.x;
        motion.motion.x := press.button.x;
        frame.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
        frame.dispatch_event (Guiyom.Events.Mouse_Button_Release, release'access);
        Clair.Test.Assertions.assert_true (reporter,
          list.get_vertical_scroll_context.get_offset = 200,
          "Pointer routing through Frame and Row pages the shared list viewport.");
        list.get_vertical_scroll_context.set_offset (0);
        press.button.y := 20;
        release.button.y := 90;
        frame.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
        frame.dispatch_event (Guiyom.Events.Mouse_Motion, motion'access);
        frame.dispatch_event (Guiyom.Events.Mouse_Button_Release, release'access);
        Clair.Test.Assertions.assert_true (reporter,
          list.get_vertical_scroll_context.get_offset > 0 and
          list.get_vertical_scroll_context.get_offset <=
            list.get_vertical_scroll_context.get_max_offset,
          "Thumb drag through the ordinary composite stays in the shared range.");
        list.set_selected_index (100_000);
        state := list.get_vertical_scroll_context.get_snapshot;
        Clair.Test.Assertions.assert_true (reporter,
          state.offset = state.content_extent - state.viewport_extent,
          "Selection visibility uses the inner viewport.");
        frame.arrange ((0, 0, 202, 62));
        Clair.Test.Assertions.assert_true (reporter,
          list.get_vertical_scroll_context.get_snapshot.viewport_extent = 60 and
          Guiyom.Widget.Tester.child_count_for_test (list.all) <= 8,
          "Resize changes viewport without growing a content-sized row pool.");
        model.item_count := 0;
        list.reload;
        frame.arrange ((0, 0, 202, 62));
        state := list.get_vertical_scroll_context.get_snapshot;
        Clair.Test.Assertions.assert_true (reporter,
          state.content_extent = 0 and state.offset = 0,
          "Empty list keeps valid shared scroll geometry.");
        model.item_count := 100_000;
        if list_first then
          Guiyom.Widget.destroy (list_owner);
          bar.draw (batch);
          bar.on_mouse_wheel (wheel'access);
          Guiyom.Widget.destroy (bar_owner);
        else
          Guiyom.Widget.destroy (bar_owner);
          list.on_mouse_wheel (wheel'access);
          Guiyom.Widget.destroy (list_owner);
        end if;
        Guiyom.Widget.destroy (owner);
        Clair.Test.Assertions.assert_true (reporter, owner = null,
          "Both sibling destruction orders leave ordinary Frame cleanup valid.");
      exception
        when others =>
          Guiyom.Widget.destroy (owner);
          raise;
      end;
    end loop;
  end test_scroll_composition;

  procedure test_fractional_border_pixels
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    lease : Guiyom.Rendering_Profile.Profile_Lease;
    renderer : Guiyom.Renderer.Renderer_Access := null;
    factory : Guiyom.Renderer_Factory.Factory_Access;
    ready : Boolean := False;
    root : Guiyom.Widget.Widget_Access := null;
    frame : constant Guiyom.Widget.Frame.Frame_Access := Guiyom.Widget.Frame.create;
    definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    batch : Guiyom.Render_Commands.Batch;
    type Pixel_Buffer is array (0 .. 64 * 64 - 1) of Interfaces.Unsigned_32;
    package Pixels is new System.Address_To_Access_Conversions (Pixel_Buffer);
    procedure require_ok (status : Clair.Status.Code) is
    begin
      if status /= Clair.Status.OK then
        raise Program_Error with "Frame raster provider operation failed";
      end if;
    end require_ok;
    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear (batch);
      Guiyom.Widget.destroy (root);
      if renderer /= null then
        require_ok (Guiyom.Renderer_Factory.destroy_renderer (factory.all, renderer));
      end if;
      if Guiyom.Rendering_Profile.is_active (lease) then
        require_ok (Guiyom.Rendering_Profile.release (lease));
      end if;
      if ready then
        require_ok (Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize (fixture));
        ready := False;
      end if;
    end cleanup;
  begin
    require_ok (Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize (fixture));
    ready := True;
    require_ok (Guiyom.Rendering_Profile.acquire
      (Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile(fixture).all, lease));
    factory := Guiyom.Renderer_Factory.from_provider
      (Guiyom.Rendering_Profile.get_graphics_provider(lease));
    require_ok (Guiyom.Renderer_Factory.create_renderer (factory.all, 64, 64, renderer));
    root := Guiyom.Widget.Tester.create_root_endpoint_probe;
    root.add_child (Guiyom.Widget.Widget_Access(frame));
    -- Preserve the square-border coverage matrix as the zero-radius policy.
    definition.metrics.control_corner_radius := 0;
    for scale_index in 1 .. 4 loop
      declare
        scales : constant array (1 .. 4) of Guiyom.Rational_Scale :=
          [(1, 1), (5, 4), (3, 2), (2, 1)];
        scale : constant Guiyom.Rational_Scale := scales(scale_index);
        widths : constant array (1 .. 5) of Guiyom.Extent := [1, 2, 3, 10, 11];
        borders : constant array (1 .. 4) of Guiyom.Extent := [0, 1, 2, 6];
      begin
        for opaque in Boolean loop
          definition.palette.border :=
            (255, 255, 255, (if opaque then 255 else 128));
          for width of widths loop
            for border of borders loop
              definition.metrics.control_border_width := border;
              Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
              frame.arrange ((0, 0, width, width));
              batch.commands.clear;
              batch.commands.append (Guiyom.Render_Commands.Command'
                (action => Guiyom.Render_Commands.Clear,
                 clear_color => Guiyom.COLOR_TRANSPARENT));
              batch.commands.append (Guiyom.Render_Commands.Command'
                (action => Guiyom.Render_Commands.Scale,
                 scales => (display_scale => scale,
                            text_scale_factor => (1, 1), font_scale => scale)));
              -- Establish a nondefault stroke width through an existing draw
              -- command, away from the border, before checking restoration.
              batch.commands.append (Guiyom.Render_Commands.Command'
                (action => Guiyom.Render_Commands.Round_Rect,
                 rrx => 40, rry => 40, rrw => 8, rrh => 8, rr_radius => 0,
                 rr_fill_color => Guiyom.COLOR_TRANSPARENT,
                 rr_border_color => Guiyom.COLOR_WHITE, rr_border_width => 7));
              frame.draw (batch);
              batch.commands.append (Guiyom.Render_Commands.Command'
                (action => Guiyom.Render_Commands.Rect,
                 rx => 20, ry => 20, rw => 8, rh => 8,
                 r_fill_color => Guiyom.COLOR_WHITE,
                 r_border_color => Guiyom.COLOR_TRANSPARENT, r_border_width => 0));
              renderer.draw_batch (batch, 0);
              declare
                pixels_ptr : constant Pixels.Object_Pointer :=
                  Pixels.To_Pointer (renderer.get_pixels(0));
                physical_width : constant Natural :=
                  Natural(Interfaces.Integer_64(width) * scale.numerator /
                          scale.denominator);
                expected : constant Interfaces.Unsigned_32 :=
                  (if border = 0 then 0 elsif opaque then 255 else 128);
                fill_center : constant Natural :=
                  Natural(24 * scale.numerator / scale.denominator);
                intact : Boolean := True;
                stroke : Float;
                cap : Skia.Paint.Cap;
              begin
                for pixel in 0 .. physical_width - 1 loop
                  intact := intact and
                    (pixels_ptr(pixel * 64) and 255) = expected and
                    (pixels_ptr(pixel) and 255) = expected;
                end loop;
                Guiyom.Renderer.Skia.Tester.get_paint_stroke
                  (Guiyom.Renderer.Skia.Object(renderer.all), stroke, cap);
                Clair.Test.Assertions.assert_true (reporter, stroke = 7.0 and cap = Skia.Paint.Butt,
                  "Inside border restores the preceding stroke width.");
                Clair.Test.Assertions.assert_true (reporter, intact,
                  "Native border edges have uniform alpha at 1x/1.25x/1.5x/2x, " &
                  "including odd/tiny allocations and exhausted interiors.");
                if width >= 10 and border in 1 .. 2 then
                  declare
                    factor : constant Float :=
                      Float(scale.numerator) / Float(scale.denominator);
                    outer_edge : constant Float := Float(width) * factor;
                    inner_edge : constant Float := Float(width - border) * factor;
                    center : constant Natural := Natural(Float'floor (outer_edge / 2.0));
                    edges_match : Boolean := True;
                    alpha : constant Float := (if opaque then 255.0 else 128.0);
                  begin
                    Clair.Test.Assertions.assert_true (reporter,
                      (pixels_ptr(center * 64 + center) and 255) = 0,
                      "A nonempty border interior remains transparent.");
                    for pixel in Natural(Float'floor(inner_edge)) ..
                      Natural(Float'ceiling(outer_edge)) + 1
                    loop
                      declare
                        coverage : constant Float := Float'max (0.0,
                          Float'min (Float(pixel + 1), outer_edge) -
                          Float'max (Float(pixel), inner_edge));
                        expected_edge : constant Integer := Integer(alpha * coverage);
                      begin
                        edges_match := edges_match and
                          abs (Integer(pixels_ptr(center * 64 + pixel) and 255) -
                               expected_edge) <= 2 and
                          abs (Integer(pixels_ptr(pixel * 64 + center) and 255) -
                               expected_edge) <= 2;
                      end;
                    end loop;
                    Clair.Test.Assertions.assert_true (reporter, edges_match,
                      "Native right/bottom support follows one inside contour, " &
                      "within two quantization levels at antialiased edges.");
                  end;
                end if;
                Clair.Test.Assertions.assert_true (reporter,
                  (pixels_ptr(fill_center * 64 + fill_center) and 255) = 255,
                  "Following filled commands retain Fill paint state.");
              end;
            end loop;
          end loop;
        end loop;
      end;
    end loop;
    -- One exhausted axis fills the complete non-square allocation. A parent
    -- clip still applies, while subsequent siblings see the original clip.
    definition.metrics.control_border_width := 2;
    definition.palette.border := Guiyom.COLOR_WHITE;
    Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
    frame.arrange ((0, 0, 11, 3));
    batch.commands.clear;
    batch.commands.append (Guiyom.Render_Commands.Command'
      (action => Guiyom.Render_Commands.Clear, clear_color => Guiyom.COLOR_TRANSPARENT));
    batch.commands.append (Guiyom.Render_Commands.Command'
      (action => Guiyom.Render_Commands.Scale,
       scales => (display_scale => (1, 1), text_scale_factor => (1, 1),
                  font_scale => (1, 1))));
    batch.commands.append (Guiyom.Render_Commands.Command'
      (action => Guiyom.Render_Commands.Save));
    batch.commands.append (Guiyom.Render_Commands.Command'
      (action => Guiyom.Render_Commands.Clip_Rect, cx => 0, cy => 0, cw => 5, ch => 10));
    frame.draw (batch);
    batch.commands.append (Guiyom.Render_Commands.Command'
      (action => Guiyom.Render_Commands.Restore));
    batch.commands.append (Guiyom.Render_Commands.Command'
      (action => Guiyom.Render_Commands.Rect, rx => 8, ry => 8, rw => 4, rh => 4,
       r_fill_color => Guiyom.COLOR_WHITE,
       r_border_color => Guiyom.COLOR_TRANSPARENT, r_border_width => 0));
    renderer.draw_batch (batch, 0);
    declare
      pixels_ptr : constant Pixels.Object_Pointer := Pixels.To_Pointer (renderer.get_pixels(0));
    begin
      Clair.Test.Assertions.assert_true (reporter,
        (pixels_ptr(1 * 64 + 4) and 255) = 255 and
        (pixels_ptr(1 * 64 + 6) and 255) = 0 and
        (pixels_ptr(9 * 64 + 9) and 255) = 255,
        "Exhausted non-square border honors ancestor clip and leaves sibling clipping unchanged.");
    end;
    -- Exercise actual rounded Frame commands, not hand-built primitives.
    -- Integral transformed bounds isolate corner cutouts from edge quantization.
    definition.metrics.control_corner_radius := 8;
    declare
      scales : constant array (1 .. 4) of Guiyom.Rational_Scale :=
        [(1, 1), (5, 4), (3, 2), (2, 1)];
      widths : constant array (1 .. 3) of Guiyom.Extent := [1, 3, 24];
      borders : constant array (1 .. 4) of Guiyom.Extent := [0, 1, 2, 20];
    begin
      for scale of scales loop
        for opaque in Boolean loop
          definition.palette.border :=
            (255, 255, 255, (if opaque then 255 else 128));
          for width of widths loop
            for border of borders loop
              definition.metrics.control_border_width := border;
              Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
              frame.arrange ((0, 0, width, width));
              batch.commands.clear;
              batch.commands.append (Guiyom.Render_Commands.Command'
                (action => Guiyom.Render_Commands.Clear,
                 clear_color => Guiyom.COLOR_TRANSPARENT));
              batch.commands.append (Guiyom.Render_Commands.Command'
                (action => Guiyom.Render_Commands.Scale,
                 scales => (display_scale => scale,
                            text_scale_factor => (1, 1), font_scale => scale)));
              batch.commands.append (Guiyom.Render_Commands.Command'
                (action => Guiyom.Render_Commands.Translate, tx => 4, ty => 4));
              frame.draw (batch);
              renderer.draw_batch (batch, 0);
              declare
                pixels_ptr : constant Pixels.Object_Pointer :=
                  Pixels.To_Pointer (renderer.get_pixels(0));
                factor : constant Float :=
                  Float(scale.numerator) / Float(scale.denominator);
                first : constant Natural := Natural(4.0 * factor);
                last : constant Natural :=
                  Natural(Float'ceiling (Float(width + 4) * factor)) - 1;
                center : constant Natural :=
                  Natural(Float'floor ((4.0 + Float(width) / 2.0) * factor));
                alpha : constant Interfaces.Unsigned_32 :=
                  (if opaque then 255 else 128);
                bounded : Boolean := True;
                painted : Boolean := False;
              begin
                for y in 0 .. 63 loop
                  for x in 0 .. 63 loop
                    declare
                      actual : constant Interfaces.Unsigned_32 :=
                        pixels_ptr(y * 64 + x) and 255;
                    begin
                      painted := painted or actual > 0;
                      bounded := bounded and actual <= alpha;
                      if x < first or x > last or y < first or y > last or
                        border = 0
                      then
                        bounded := bounded and actual = 0;
                      end if;
                    end;
                  end loop;
                end loop;
                Clair.Test.Assertions.assert_true (reporter,
                  bounded and (painted = (border > 0)),
                  "Rounded Frame stays inside bounds with single alpha coverage, " &
                  "including zero, tiny and exhausted interiors at every scale.");
                if width = 24 and border > 0 then
                  Clair.Test.Assertions.assert_true (reporter,
                    (pixels_ptr(first * 64 + first) and 255) = 0 and
                    (pixels_ptr(first * 64 + last) and 255) = 0 and
                    (pixels_ptr(last * 64 + first) and 255) = 0 and
                    (pixels_ptr(last * 64 + last) and 255) = 0 and
                    (pixels_ptr(first * 64 + center) and 255) = alpha and
                    (pixels_ptr(center * 64 + first) and 255) = alpha,
                    "All four corners are cut out while straight edges retain Theme alpha.");
                  Clair.Test.Assertions.assert_true (reporter,
                    (pixels_ptr(center * 64 + center) and 255) =
                      (if border <= 2 then 0 else alpha),
                    "Rounded Frame keeps an open interior or fills an exhausted one.");
                end if;
              end;
            end loop;
          end loop;
        end loop;
      end loop;
    end;
    -- Batch validation rejects malformed state before begin_frame or any
    -- native draw, even when a preceding command would clear the old pixels.
    for invalid in 1 .. 5 loop
      declare
        rect : Guiyom.Rect := (0, 0, 10, 10);
        border : Guiyom.Coord := 1;
        rejected : Boolean := False;
        before : constant Pixel_Buffer :=
          Pixels.To_Pointer (renderer.get_pixels(0)).all;
      begin
        case invalid is
          when 1 => rect.width := 0;
          when 2 => rect.height := -1;
          when 3 => border := -1;
          when 4 => rect.x := Guiyom.Coord'last;
          when 5 => rect.y := Guiyom.Coord'last;
        end case;
        batch.commands.clear;
        batch.commands.append (Guiyom.Render_Commands.Command'
          (action => Guiyom.Render_Commands.Clear, clear_color => Guiyom.COLOR_BLACK));
        batch.commands.append (Guiyom.Render_Commands.Command'
          (action => Guiyom.Render_Commands.Inset_Rect_Border,
           border_rect => rect, border_width => border,
           border_color => Guiyom.COLOR_WHITE));
        begin
          renderer.draw_batch (batch, 0);
        exception
          when Program_Error => rejected := True;
        end;
        Clair.Test.Assertions.assert_true (reporter,
          rejected and before = Pixels.To_Pointer (renderer.get_pixels(0)).all,
          "Malformed border geometry fails before native frame mutation.");
      end;
    end loop;
    cleanup;
  exception
    when others => cleanup; raise;
  end test_fractional_border_pixels;

  procedure test_full_bounds_child
    (reporter : in out Clair.Test.Reporter.Context)
  is
    frame : Guiyom.Widget.Frame.Frame_Access;
    owner, orphan : Guiyom.Widget.Widget_Access := null;
    child : Probe_Access;
    batch : Guiyom.Render_Commands.Batch;
    finite : constant Guiyom.Measure_Constraints :=
      (horizontal => (0, Guiyom.finite_limit (13)),
       vertical => (0, Guiyom.finite_limit (11)));
    extents : constant array (Positive range <>) of Guiyom.Extent :=
      [0, 1, 2, 3, 16, 31, Guiyom.Extent'Last];
    child_position, frame_position, position : Natural;

    procedure destroy_once (item : in out Guiyom.Widget.Widget_Access) is
      owned : Guiyom.Widget.Widget_Access := item;
    begin
      item := null;
      Guiyom.Widget.destroy (owned);
    exception
      when others => GNAT.OS_Lib.OS_Exit (87);
    end destroy_once;
  begin
    for full_bounds in Boolean loop
      frame := Guiyom.Widget.Frame.create (full_bounds_child => full_bounds);
      owner := Guiyom.Widget.Widget_Access(frame);
      frame.measure (UNBOUNDED);
      Clair.Test.Assertions.assert_true (reporter,
        frame.get_measure_result.preferred =
          (if full_bounds then Guiyom.Size'(0, 0) else Guiyom.Size'(2, 2)),
        "Full-bounds Frame has no layout inset; default empty Frame keeps its inset.");
      child := new Probe;
      orphan := Guiyom.Widget.Widget_Access(child);
      begin
        frame.add_child (orphan);
      exception
        when others => GNAT.OS_Lib.OS_Exit (87);
      end;
      orphan := null;
      frame.measure (finite);
      Clair.Test.Assertions.assert_true (reporter,
        child.measured.horizontal.maximum = Guiyom.finite_limit
          (if full_bounds then 13 else 11) and then
        child.measured.vertical.maximum = Guiyom.finite_limit
          (if full_bounds then 11 else 9) and then
        frame.get_measure_result =
          (if full_bounds then child.result else
             Guiyom.Measure_Result'(minimum => (5, 4), preferred => (9, 7))),
        "The immutable opt-in changes only its own inset; default measurement is preserved.");
      frame.measure (UNBOUNDED);
      Clair.Test.Assertions.assert_true (reporter,
        child.measured.horizontal.maximum.kind = Guiyom.Unbounded and then
        child.measured.vertical.maximum.kind = Guiyom.Unbounded,
        "Both Frame modes preserve unbounded child constraints.");
      for width of extents loop
        for height of extents loop
          frame.arrange ((0, 0, width, height));
          if full_bounds then
            Clair.Test.Assertions.assert_true (reporter,
              child.get_geometry = (0, 0, width, height),
              "Opt-in child uses exact full local bounds at zero, tiny, odd and maximum sizes.");
          end if;
        end loop;
      end loop;
      frame.arrange ((0, 0, 31, 16));
      -- This Probe emits only scalar commands, with no paragraph resources.
      batch.commands.clear;
      frame.draw (batch);
      child_position := 0; frame_position := 0; position := 0;
      for command of batch.commands loop
        position := position + 1;
        if command.action = Guiyom.Render_Commands.Rect then
          child_position := position;
        elsif command.action = Guiyom.Render_Commands.Inset_Round_Rect then
          frame_position := position;
          Clair.Test.Assertions.assert_true (reporter,
            command.rrw = 31 and then command.rrh = 16 and then
            command.rr_radius = 8 and then command.rr_border_width = 1,
            "Full-bounds layout retains the same R8 Frame contour and border width.");
        end if;
      end loop;
      Clair.Test.Assertions.assert_true (reporter,
        child_position > 0 and then frame_position > 0 and then
        (if full_bounds then frame_position > child_position
         else frame_position < child_position),
        "Only the opt-in paints the Frame after the real child command.");
      destroy_once (owner);
      batch.commands.clear;
    end loop;
  exception
    when others =>
      destroy_once (orphan);
      destroy_once (owner);
      raise;
  end test_full_bounds_child;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario (reporter, "Frame full-bounds child opt-in",
      test_full_bounds_child'access);
    Clair.Test.Reporter.run_scenario (reporter, "Frame fractional border pixels",
      test_fractional_border_pixels'access);
    Clair.Test.Reporter.run_scenario (reporter, "Frame generic scroll composition",
      test_scroll_composition'access);
    Clair.Test.Reporter.run_scenario (reporter, "Frame Theme reparent scale and focus",
      test_theme_reparent_scale_and_focus'access);
    Clair.Test.Reporter.run_scenario (reporter, "Frame measure",
      test_measure'access);
    Clair.Test.Reporter.run_scenario (reporter, "Frame geometry and immutable batch",
      test_geometry_and_snapshot'access);
    Clair.Test.Reporter.run_scenario (reporter, "Frame structure and lifecycle",
      test_structure_and_cleanup'access);
    Clair.Test.Reporter.run_scenario (reporter, "Frame staged attachment rejection",
      test_staged_attachment_rejection'access);
    Clair.Test.Reporter.run_scenario (reporter, "Frame interrupted child cleanup",
      test_interrupted_cleanup'access);
    Clair.Test.Reporter.run_scenario (reporter, "Frame C constructor",
      test_c_constructor'access);
  end run;

end Tests.Frame_Contract;

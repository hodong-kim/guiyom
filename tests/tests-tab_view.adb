-- ============================================================================
-- tests-tab_view.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Tags;
with Interfaces;
with System;
with Ada.Exceptions;
with Guiyom.Render_Commands;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Events;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Presentation;
with Guiyom.Widget.Window.Tester;
with Guiyom.Fonts;
with Guiyom.Widget.Label;
with Guiyom.Widget.Label.Tester;
with Guiyom.Widget.Expander;
with Guiyom.Widget.Layout.Box;
with Guiyom.Widget.Layout.Grid;
with Guiyom.Widget.Layout.Stack;
with Guiyom.Widget.Split_Pane;
with Guiyom.Widget.Tab_View.Tester;
with Guiyom.Render_Resources;
with Guiyom.Text_Layout_Provider;
with Guiyom.Theme.Guiyom;
with Guiyom.Text_Layout.Reference_Provider;
with Guiyom.Text_Layout_Factory;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.Tab_View;
with Guiyom.Widget.Tester;

package body Tests.Tab_View is

  use type Clair.Status.Code;
  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Coord;
  use type Guiyom.Measure_Result;
  use type Guiyom.Rect;
  use type Guiyom.Text_Layout_Provider.Provider_Access;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Color_RGBA;
  use type Guiyom.Widget.Label.Label_Access;
  use type Guiyom.Widget.Tab_View.Tab_View_Access;

  type Test_Widget is new Guiyom.Widget.Object with null record;

  type Focus_Counting_Widget is new Guiyom.Widget.Object with record
    focus_out_count : Natural := 0;
  end record;
  type Focus_Counting_Widget_Access is access all Focus_Counting_Widget;

  overriding procedure on_focus_out
    (self    : in out Focus_Counting_Widget;
     ev      : access constant Guiyom.Events.Event;
     context : Guiyom.Widget.Focus_Context)
  is
  begin
    self.focus_out_count := self.focus_out_count + 1;
    Guiyom.Widget.on_focus_out (Guiyom.Widget.Object(self), ev, context);
  end on_focus_out;

  type Counting_Widget is new Guiyom.Widget.Object with record
    measure_count : Natural := 0;
    arrange_count : Natural := 0;
    draw_count    : Natural := 0;
  end record;
  type Counting_Widget_Access is access all Counting_Widget;

  overriding function on_measure
    (self        : in out Counting_Widget;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result;

  overriding procedure on_arrange
    (self           : in out Counting_Widget;
     allocated_rect : Guiyom.Rect);

  overriding procedure on_draw
    (self  : in out Counting_Widget;
     batch : in out Guiyom.Render_Commands.Batch);

  overriding function on_measure
    (self        : in out Counting_Widget;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    pragma unreferenced (constraints);
  begin
    self.measure_count := self.measure_count + 1;
    return
      (minimum   => (width => 10, height => 8),
       preferred => (width => 50, height => 30));
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Counting_Widget;
     allocated_rect : Guiyom.Rect)
  is
    pragma unreferenced (allocated_rect);
  begin
    self.arrange_count := self.arrange_count + 1;
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Counting_Widget;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    pragma unreferenced (batch);
  begin
    self.draw_count := self.draw_count + 1;
  end on_draw;

  function new_page return Guiyom.Widget.Widget_Access is
  begin
    return new Test_Widget;
  end new_page;

  type Tracking_Tab_View is new Guiyom.Widget.Tab_View.Object with record
    selection_changes  : Natural := 0;
    focus_in_count     : Natural := 0;
    reenter_index      : Natural := 0;
    focus_reenter_index : Natural := 0;
    focus_root : Guiyom.Widget.Widget_Access := null;
    focus_target : Guiyom.Widget.Widget_Access := null;
    return_focus : Boolean := False;
    destroy_root : access Guiyom.Widget.Widget_Access := null;
    indicator_seen : access Boolean := null;
  end record;
  type Tracking_Tab_View_Access is access all Tracking_Tab_View;

  overriding procedure on_focus_in
    (self    : in out Tracking_Tab_View;
     ev      : access constant Guiyom.Events.Event;
     context : Guiyom.Widget.Focus_Context);

  overriding procedure on_selection_changed (self : in out Tracking_Tab_View)
  is
    requested : constant Natural := self.reenter_index;
  begin
    self.selection_changes := self.selection_changes + 1;
    self.reenter_index := 0;
    if requested /= 0 then
      self.set_selected_index (Positive(requested));
    end if;
    if self.indicator_seen /= null then
      self.indicator_seen.all := self.is_focus_visible;
    end if;
    if self.focus_root /= null then
      Guiyom.Widget.Tester.request_root_probe_focus_for_test
        (self.focus_root, self.focus_target);
      if self.return_focus then
        Guiyom.Widget.Tester.request_root_probe_focus_for_test
          (self.focus_root, self'unchecked_access, show_indicator => False);
      end if;
    end if;
    if self.destroy_root /= null then
      Guiyom.Widget.destroy (self.destroy_root.all);
    end if;
  end on_selection_changed;

  overriding procedure on_focus_in
    (self    : in out Tracking_Tab_View;
     ev      : access constant Guiyom.Events.Event;
     context : Guiyom.Widget.Focus_Context)
  is
    requested : constant Natural := self.focus_reenter_index;
  begin
    self.focus_in_count := self.focus_in_count + 1;
    Guiyom.Widget.Tab_View.on_focus_in
      (Guiyom.Widget.Tab_View.Object(self), ev, context);
    self.focus_reenter_index := 0;
    if requested /= 0 then
      self.set_selected_index (Positive(requested));
    end if;
  end on_focus_in;

  procedure destroy_widget (widget : in out Guiyom.Widget.Widget_Access) is
  begin
    if widget /= null then
      Guiyom.Widget.destroy (widget);
    end if;
  end destroy_widget;

  procedure destroy_tracking_tab
    (tab : in out Tracking_Tab_View_Access)
  is
    widget : Guiyom.Widget.Widget_Access :=
      (if tab = null then null else Guiyom.Widget.Widget_Access(tab));
  begin
    destroy_widget (widget);
    tab := null;
  end destroy_tracking_tab;

  DETACH_CONSTRAINTS : constant Guiyom.Measure_Constraints :=
    (horizontal => (minimum => 0, maximum => Guiyom.finite_limit (240)),
     vertical => (minimum => 0, maximum => Guiyom.finite_limit (160)));

  function boundary_of (widget : Guiyom.Widget.Widget_Access)
  return Guiyom.Widget.Widget_Access
  is
    token : Guiyom.Widget.Lock_Token;
    target : Guiyom.Widget.Widget_Access;
  begin
    widget.acquire (token);
    target := Guiyom.Widget.Tester.lease_target_for_test (token);
    Guiyom.Widget.release (token);
    return target;
  end boundary_of;

  type Retirement_Probe is new Guiyom.Widget.Object with record
    fail_next : Boolean := False;
    observed_parent : Guiyom.Widget.Widget_Access := null;
    observed_boundary : Guiyom.Widget.Widget_Access := null;
  end record;
  type Retirement_Probe_Access is access all Retirement_Probe;

  overriding procedure on_input_retired_locked
    (self : in out Retirement_Probe;
     scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean);

  overriding procedure on_input_retired_locked
    (self : in out Retirement_Probe;
     scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean)
  is
    pragma unreferenced (scope, repaint_needed);
  begin
    if self.fail_next then
      self.fail_next := False;
      self.observed_parent := self.get_parent;
      self.observed_boundary := boundary_of (self'unchecked_access);
      raise Constraint_Error with "injected page input retirement failure";
    end if;
  end on_input_retired_locked;

  type Detach_Fixture is limited record
    root : Guiyom.Widget.Widget_Access := null;
    tab : Guiyom.Widget.Tab_View.Tab_View_Access := null;
    acquired : Boolean := False;
  end record;

  procedure finish_detach_fixture (fixture : in out Detach_Fixture)
  is
    status : Clair.Status.Code;
  begin
    destroy_widget (fixture.root);
    fixture.tab := null;
    if fixture.acquired then
      status := Guiyom.Text_Layout.Reference_Provider.get_provider.all.release;
      fixture.acquired := False;
      if status /= Clair.Status.OK then
        raise Program_Error with "Detach fixture Provider release failed";
      end if;
    end if;
  end finish_detach_fixture;

  procedure start_detach_fixture
    (fixture : in out Detach_Fixture;
     with_layouts : Boolean := False)
  is
    status : Clair.Status.Code;
  begin
    if with_layouts then
      Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
      Guiyom.Text_Layout.Reference_Provider.set_emit_paragraph_resources (True);
      status := Guiyom.Text_Layout.Reference_Provider.get_provider.all.acquire;
      if status /= Clair.Status.OK then
        raise Program_Error with "Detach fixture Provider acquisition failed";
      end if;
      fixture.acquired := True;
    end if;
    fixture.root := Guiyom.Widget.Tester.create_root_endpoint_probe;
    if with_layouts then
      fixture.root.bind_text_layout_factory
        (Guiyom.Text_Layout.Reference_Provider.get_factory);
    end if;
    fixture.tab := Guiyom.Widget.Tab_View.create;
    fixture.root.add_child (Guiyom.Widget.Widget_Access(fixture.tab));
  exception
    when others =>
      finish_detach_fixture (fixture);
      raise;
  end start_detach_fixture;

  type Test_Box is new Guiyom.Widget.Layout.Box.Object with null record;

  overriding function get_orientation (self : Test_Box)
  return Guiyom.Widget.Layout.Box.Orientation_Kind;

  overriding function get_orientation (self : Test_Box)
  return Guiyom.Widget.Layout.Box.Orientation_Kind
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Widget.Layout.Box.Horizontal;
  end get_orientation;

  procedure test_state_selection_and_titles
    (reporter : in out Clair.Test.Reporter.Context)
  is
    tab : Tracking_Tab_View_Access := new Tracking_Tab_View;
    first  : constant Guiyom.Widget.Widget_Access := new_page;
    second : constant Guiyom.Widget.Widget_Access := new_page;
    third  : constant Guiyom.Widget.Widget_Access := new_page;
    rejected : Boolean;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       tab.get_page_count = 0 and then tab.get_selected_index = 0,
       "A new Tab_View must start empty with no selection.");

    tab.add_page ("One", first);
    Clair.Test.Assertions.assert_true
      (reporter,
       tab.get_page_count = 1 and then
       tab.get_selected_index = 1 and then
       first.all.is_visible and then
       tab.selection_changes = 1,
       "The first page must become the one visible selected page.");

    tab.add_page ("Two", second);
    tab.add_page ("Three", third);
    Clair.Test.Assertions.assert_true
      (reporter,
       tab.get_page_count = 3 and then
       tab.get_selected_index = 1 and then
       first.all.is_visible and then
       not second.all.is_visible and then
       not third.all.is_visible and then
       tab.selection_changes = 1,
       "Later pages must preserve selection and remain inactive.");
    Clair.Test.Assertions.assert_true
      (reporter,
       tab.get_page_title (1) = "One" and then
       tab.get_page_title (2) = "Two" and then
       tab.get_page_title (3) = "Three",
       "Page titles must preserve ordered page metadata.");

    tab.set_selected_index (2);
    Clair.Test.Assertions.assert_true
      (reporter,
       tab.get_selected_index = 2 and then
       not first.all.is_visible and then
       second.all.is_visible and then
       not third.all.is_visible and then
       tab.selection_changes = 2,
       "Selection must switch exactly the outgoing and incoming page " &
       "visibility.");

    tab.set_selected_index (2);
    Clair.Test.Assertions.assert_true
      (reporter,
       tab.selection_changes = 2,
       "Selecting the current page must be a strict semantic no-op.");

    rejected := False;
    begin
      tab.set_selected_index (4);
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then tab.get_selected_index = 2 and then
       second.all.is_visible and then tab.selection_changes = 2,
       "Invalid selection must fail before visible or selected state changes.");

    tab.set_page_title (2, "Second");
    Clair.Test.Assertions.assert_true
      (reporter,
       tab.get_page_title (2) = "Second",
       "Title replacement must commit the complete new title.");

    rejected := False;
    begin
      tab.set_page_title (2, "");
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then tab.get_page_title (2) = "Second",
       "Empty title replacement must preserve the prior title.");

    destroy_tracking_tab (tab);
  exception
    when others =>
      destroy_tracking_tab (tab);
      raise;
  end test_state_selection_and_titles;

  procedure test_structural_admission_and_detach
    (reporter : in out Clair.Test.Reporter.Context)
  is
    tab : Tracking_Tab_View_Access := new Tracking_Tab_View;
    old_parent : aliased Test_Widget;
    new_parent : aliased Test_Widget;
    attached : Guiyom.Widget.Widget_Access := new_page;
    generic_page : Guiyom.Widget.Widget_Access := new_page;
    first    : Guiyom.Widget.Widget_Access := new_page;
    second   : Guiyom.Widget.Widget_Access := new_page;
    third    : constant Guiyom.Widget.Widget_Access := new_page;
    detached : Guiyom.Widget.Widget_Access := null;
    rejected : Boolean;
  begin
    rejected := False;
    begin
      Guiyom.Widget.add_child (tab.all, generic_page);
    exception
      when Program_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then generic_page.all.get_parent = null and then
       tab.get_page_count = 0,
       "Generic add_child must be rejected before Tab_View topology changes.");

    rejected := False;
    begin
      tab.add_page ("", generic_page);
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then generic_page.all.get_parent = null and then
       tab.get_page_count = 0,
       "Empty page title must be rejected before ownership changes.");
    destroy_widget (generic_page);

    old_parent.add_child (attached);
    rejected := False;
    begin
      tab.add_page ("Attached", attached);
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then
       attached.all.get_parent = old_parent'unchecked_access and then
       tab.get_page_count = 0,
       "add_page must reject an already attached page without reparenting it.");
    old_parent.remove_child (attached);
    destroy_widget (attached);

    tab.add_page ("One", first);
    tab.add_page ("Two", second);
    tab.add_page ("Three", third);

    rejected := False;
    begin
      detached := tab.detach_page (4);
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then detached = null and then
       tab.get_page_count = 3 and then tab.get_selected_index = 1,
       "Invalid detach must preserve page topology and selection.");

    rejected := False;
    begin
      Guiyom.Widget.remove_child (tab.all, second);
    exception
      when Program_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then tab.get_page_count = 3 and then
       second.all.get_parent = Guiyom.Widget.Widget_Access(tab),
       "Live Tab_View page removal must require detach_page.");

    rejected := False;
    begin
      new_parent.add_child (second);
    exception
      when Program_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then tab.get_page_count = 3 and then
       second.all.get_parent = Guiyom.Widget.Widget_Access(tab),
       "Generic reparent must not detach a live Tab_View page.");

    tab.set_selected_index (2);
    detached := tab.detach_page (2);
    Clair.Test.Assertions.assert_true
      (reporter,
       detached = second and then detached.all.get_parent = null and then
       detached.all.is_visible and then
       tab.get_page_count = 2 and then tab.get_selected_index = 2 and then
       third.all.is_visible and then tab.selection_changes = 3,
       "Detaching the selected middle page must select its successor.");
    second := null;
    destroy_widget (detached);

    detached := tab.detach_page (1);
    Clair.Test.Assertions.assert_true
      (reporter,
       detached = first and then tab.get_page_count = 1 and then
       tab.get_selected_index = 1 and then tab.selection_changes = 3,
       "Detaching before selection must preserve the same selected page.");
    first := null;
    destroy_widget (detached);

    detached := tab.detach_page (1);
    Clair.Test.Assertions.assert_true
      (reporter,
       detached = third and then tab.get_page_count = 0 and then
       tab.get_selected_index = 0 and then tab.selection_changes = 4,
       "Detaching the final selected page must clear selection.");
    destroy_widget (detached);

    destroy_tracking_tab (tab);
  exception
    when others =>
      destroy_widget (detached);
      destroy_tracking_tab (tab);
      raise;
  end test_structural_admission_and_detach;

  procedure test_selection_callback_reentry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    tab : Tracking_Tab_View_Access := new Tracking_Tab_View;
    first  : constant Guiyom.Widget.Widget_Access := new_page;
    second : constant Guiyom.Widget.Widget_Access := new_page;
  begin
    tab.add_page ("One", first);
    tab.add_page ("Two", second);
    tab.reenter_index := 1;
    tab.set_selected_index (2);

    Clair.Test.Assertions.assert_true
      (reporter,
       tab.get_selected_index = 1 and then
       first.all.is_visible and then not second.all.is_visible and then
       tab.selection_changes = 3,
       "Selection callback must run unlocked and may reenter selection " &
       "safely.");

    destroy_tracking_tab (tab);
  exception
    when others =>
      destroy_tracking_tab (tab);
      raise;
  end test_selection_callback_reentry;

  procedure test_header_layout_failure_retains_owner
    (reporter : in out Clair.Test.Reporter.Context)
  is
    tab : Guiyom.Widget.Tab_View.Tab_View_Access :=
      Guiyom.Widget.Tab_View.create;
    widget : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(tab);
    page : constant Guiyom.Widget.Widget_Access := new_page;
    provider : Guiyom.Text_Layout_Provider.Provider_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_provider;
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_factory;
    status : Clair.Status.Code;
    diagnostics : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    failed : Boolean := False;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    if factory = null then
      raise Program_Error with "Tab_View reference text layout factory missing";
    end if;
    status := Guiyom.Text_Layout_Provider.acquire (provider.all);
    if status /= Clair.Status.OK then
      raise Program_Error with "Tab_View reference typography acquire failed";
    end if;

    tab.bind_text_layout_factory (factory);
    tab.add_page ("Retry title", page);
    Guiyom.Text_Layout.Reference_Provider.fail_compute_on (1);
    begin
      tab.measure
        ((horizontal =>
            (minimum => 0, maximum => Guiyom.finite_limit (120)),
          vertical =>
            (minimum => 0, maximum => Guiyom.finite_limit (100))));
    exception
      when Program_Error =>
        failed := True;
    end;

    diagnostics := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       failed and then diagnostics.create_successes = 1 and then
       diagnostics.live_layouts = 1,
       "Failed header shaping must retain its exact owned layout for retry.");

    Guiyom.Text_Layout.Reference_Provider.fail_compute_on (0);
    tab.measure
      ((horizontal =>
          (minimum => 0, maximum => Guiyom.finite_limit (120)),
        vertical =>
          (minimum => 0, maximum => Guiyom.finite_limit (100))));
    diagnostics := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       diagnostics.create_successes = 1 and then
       diagnostics.live_layouts = 1 and then
       diagnostics.compute_successes = 1,
       "Header shaping retry must reuse the retained layout instead of " &
       "reallocating.");

    Guiyom.Widget.destroy (widget);
    tab := null;
    diagnostics := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       diagnostics.live_layouts = 0,
       "A retained failed header layout must still be released at " &
       "destruction.");

    status := Guiyom.Text_Layout_Provider.release (provider.all);
    if status /= Clair.Status.OK then
      raise Program_Error with "Tab_View reference typography release failed";
    end if;
    provider := null;
  exception
    when others =>
      Guiyom.Text_Layout.Reference_Provider.fail_compute_on (0);
      destroy_widget (widget);
      if provider /= null then
        status := Guiyom.Text_Layout_Provider.release (provider.all);
        provider := null;
      end if;
      raise;
  end test_header_layout_failure_retains_owner;

  procedure test_layout_render_and_resource_bounds
    (reporter : in out Clair.Test.Reporter.Context)
  is
    tab : Guiyom.Widget.Tab_View.Tab_View_Access :=
      Guiyom.Widget.Tab_View.create;
    widget : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(tab);
    first  : constant Counting_Widget_Access := new Counting_Widget;
    second : constant Counting_Widget_Access := new Counting_Widget;
    third  : constant Counting_Widget_Access := new Counting_Widget;
    detached : Guiyom.Widget.Widget_Access := null;
    provider : Guiyom.Text_Layout_Provider.Provider_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_provider;
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_factory;
    status : Clair.Status.Code;
    batch  : Guiyom.Render_Commands.Batch;
    result : Guiyom.Measure_Result;
    page_geometry : Guiyom.Rect;
    before_repeat : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    after_repeat  : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    after_detach  : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    after_destroy : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    round_rects : Natural := 0;
    clips       : Natural := 0;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    Guiyom.Text_Layout.Reference_Provider.set_emit_paragraph_resources (True);
    if factory = null then
      raise Program_Error with "Tab_View reference text layout factory missing";
    end if;
    status := Guiyom.Text_Layout_Provider.acquire (provider.all);
    if status /= Clair.Status.OK then
      raise Program_Error with "Tab_View reference typography acquire failed";
    end if;

    tab.bind_text_layout_factory (factory);
    tab.add_page ("First", Guiyom.Widget.Widget_Access(first));
    tab.add_page ("Second", Guiyom.Widget.Widget_Access(second));
    tab.add_page ("Third", Guiyom.Widget.Widget_Access(third));
    tab.set_selected_index (2);

    tab.measure
      ((horizontal =>
          (minimum => 0, maximum => Guiyom.finite_limit (64)),
        vertical =>
          (minimum => 0, maximum => Guiyom.finite_limit (100))));
    result := tab.get_measure_result;
    tab.arrange ((x => 0, y => 0, width => 64, height => 100));
    tab.draw (batch);

    page_geometry := second.get_geometry;
    Clair.Test.Assertions.assert_true
      (reporter,
       first.measure_count = 0 and then first.arrange_count = 0 and then
       first.draw_count = 0 and then
       second.measure_count = 1 and then second.arrange_count = 1 and then
       second.draw_count = 1 and then
       third.measure_count = 0 and then third.arrange_count = 0 and then
       third.draw_count = 0,
       "Tab_View layout/draw must touch only the selected page subtree.");
    Clair.Test.Assertions.assert_true
      (reporter,
       result.preferred.height >= 32 and then
       page_geometry.y >= 32 and then
       page_geometry.height = 100 - page_geometry.y,
       "Tab_View must reserve one header strip above the selected page.");

    for command of batch.commands loop
      if command.action in Guiyom.Render_Commands.Round_Rect |
                            Guiyom.Render_Commands.Inset_Round_Rect then
        round_rects := round_rects + 1;
      elsif command.action = Guiyom.Render_Commands.Clip_Rect then
        clips := clips + 1;
        Clair.Test.Assertions.assert_true
          (reporter,
           command.cw = 64 and then command.ch >= 32,
           "Tab_View header clipping must use the allocated logical viewport.");
      end if;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       clips = 1 and then round_rects = 2 and then
       Guiyom.Render_Resources.length (batch.paragraph_resources) = 2,
       "A narrow Tab_View must stop header rendering after visible tabs.");

    before_repeat := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       before_repeat.create_successes = 3 and then
       before_repeat.live_layouts = 3,
       "Tab_View must own one cached Text layout per tab title.");

    Guiyom.Render_Commands.clear (batch);
    tab.measure
      ((horizontal =>
          (minimum => 0, maximum => Guiyom.finite_limit (64)),
        vertical =>
          (minimum => 0, maximum => Guiyom.finite_limit (100))));
    after_repeat := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       after_repeat.create_successes = before_repeat.create_successes and then
       after_repeat.live_layouts = 3 and then
       second.measure_count = 2 and then
       first.measure_count = 0 and then third.measure_count = 0,
       "Repeated measure must reuse header layouts and still skip inactive " &
       "pages.");

    tab.bind_text_layout_factory (null);
    after_repeat := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       after_repeat.live_layouts = 0,
       "Removing the Text Layout factory must release every header layout.");
    tab.bind_text_layout_factory (factory);
    tab.measure
      ((horizontal =>
          (minimum => 0, maximum => Guiyom.finite_limit (64)),
        vertical =>
          (minimum => 0, maximum => Guiyom.finite_limit (100))));
    after_repeat := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       after_repeat.create_successes = 6 and then after_repeat.live_layouts = 3,
       "Rebinding the Text Layout factory must lazily rebuild exact-owner " &
       "layouts.");

    tab.set_page_title (1, "First renamed");
    tab.measure
      ((horizontal =>
          (minimum => 0, maximum => Guiyom.finite_limit (64)),
        vertical =>
          (minimum => 0, maximum => Guiyom.finite_limit (100))));
    after_repeat := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       after_repeat.create_successes = 6 and then after_repeat.live_layouts = 3,
       "Title replacement must reuse the exact cached layout owner.");

    detached := tab.detach_page (1);
    after_detach := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       after_detach.live_layouts = 2,
       "Detaching a page must release its header Text layout.");
    destroy_widget (detached);

    Guiyom.Render_Commands.clear (batch);
    Guiyom.Widget.destroy (widget);
    tab := null;
    after_destroy := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       after_destroy.live_layouts = 0,
       "Tab_View destruction must release all remaining header layouts.");

    status := Guiyom.Text_Layout_Provider.release (provider.all);
    if status /= Clair.Status.OK then
      raise Program_Error with "Tab_View reference typography release failed";
    end if;
    provider := null;
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      destroy_widget (detached);
      destroy_widget (widget);
      if provider /= null then
        status := Guiyom.Text_Layout_Provider.release (provider.all);
        provider := null;
      end if;
      raise;
  end test_layout_render_and_resource_bounds;

  procedure test_theme_and_logical_scale
    (reporter : in out Clair.Test.Reporter.Context)
  is
    scale_one : constant Guiyom.Scale_Set :=
      (display_scale     => Guiyom.UNIT_SCALE,
       text_scale_factor => Guiyom.UNIT_SCALE,
       font_scale        => Guiyom.UNIT_SCALE);
    scale_two : constant Guiyom.Scale_Set :=
      (display_scale     => (numerator => 2, denominator => 1),
       text_scale_factor => Guiyom.UNIT_SCALE,
       font_scale        => (numerator => 2, denominator => 1));
    light_theme : constant Guiyom.Theme.Definition := Guiyom.Theme.Guiyom.light;
    dark_theme  : constant Guiyom.Theme.Definition := Guiyom.Theme.Guiyom.dark;
    provider : Guiyom.Text_Layout_Provider.Provider_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_provider;
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_factory;
    status : Clair.Status.Code;
    light_one_root : Guiyom.Widget.Widget_Access := null;
    light_two_root : Guiyom.Widget.Widget_Access := null;
    dark_root      : Guiyom.Widget.Widget_Access := null;
    light_one_tab : Guiyom.Widget.Tab_View.Tab_View_Access := null;
    light_two_tab : Guiyom.Widget.Tab_View.Tab_View_Access := null;
    dark_tab      : Guiyom.Widget.Tab_View.Tab_View_Access := null;
    light_one_page : Counting_Widget_Access := null;
    light_two_page : Counting_Widget_Access := null;
    dark_page      : Counting_Widget_Access := null;
    light_one_batch : Guiyom.Render_Commands.Batch;
    light_two_batch : Guiyom.Render_Commands.Batch;
    dark_batch      : Guiyom.Render_Commands.Batch;
    light_one_result : Guiyom.Measure_Result;
    light_two_result : Guiyom.Measure_Result;
    light_one_fill : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT;
    dark_fill      : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT;
    found_light    : Boolean := False;
    found_dark     : Boolean := False;

    procedure setup
      (root  : in out Guiyom.Widget.Widget_Access;
       tab   : out Guiyom.Widget.Tab_View.Tab_View_Access;
       page  : out Counting_Widget_Access;
       scale : Guiyom.Scale_Set;
       theme : Guiyom.Theme.Definition)
    is
    begin
      root := Guiyom.Widget.Tester.create_root_endpoint_probe
        (scales => scale, theme => theme);
      root.all.bind_text_layout_factory (factory);
      tab  := Guiyom.Widget.Tab_View.create;
      page := new Counting_Widget;
      root.all.add_child (Guiyom.Widget.Widget_Access(tab));
      tab.add_page ("Theme tab", Guiyom.Widget.Widget_Access(page));
      tab.measure
        ((horizontal =>
            (minimum => 0, maximum => Guiyom.finite_limit (120)),
          vertical =>
            (minimum => 0, maximum => Guiyom.finite_limit (100))));
      tab.arrange ((x => 0, y => 0, width => 120, height => 100));
    end setup;

    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear (light_one_batch);
      Guiyom.Render_Commands.clear (light_two_batch);
      Guiyom.Render_Commands.clear (dark_batch);
      destroy_widget (light_one_root);
      destroy_widget (light_two_root);
      destroy_widget (dark_root);
      light_one_tab  := null;
      light_two_tab  := null;
      dark_tab       := null;
      light_one_page := null;
      light_two_page := null;
      dark_page      := null;
    end cleanup;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    Guiyom.Text_Layout.Reference_Provider.set_emit_paragraph_resources (True);
    if factory = null then
      raise Program_Error with "Tab_View reference text layout factory missing";
    end if;
    status := Guiyom.Text_Layout_Provider.acquire (provider.all);
    if status /= Clair.Status.OK then
      raise Program_Error with "Tab_View reference typography acquire failed";
    end if;

    setup
      (light_one_root, light_one_tab, light_one_page, scale_one, light_theme);
    setup
      (light_two_root, light_two_tab, light_two_page, scale_two, light_theme);
    setup (dark_root, dark_tab, dark_page, scale_two, dark_theme);

    light_one_result := light_one_tab.get_measure_result;
    light_two_result := light_two_tab.get_measure_result;
    Clair.Test.Assertions.assert_true
      (reporter,
       light_one_result = light_two_result and then
       light_one_page.get_geometry = light_two_page.get_geometry,
       "Tab_View must keep Theme geometry logical across display scale.");

    light_one_tab.draw (light_one_batch);
    light_two_tab.draw (light_two_batch);
    dark_tab.draw (dark_batch);

    for command of light_one_batch.commands loop
      if not found_light and then
         command.action in Guiyom.Render_Commands.Round_Rect |
                            Guiyom.Render_Commands.Inset_Round_Rect
      then
        light_one_fill := command.rr_fill_color;
        found_light := True;
      end if;
    end loop;
    for command of dark_batch.commands loop
      if not found_dark and then
         command.action in Guiyom.Render_Commands.Round_Rect |
                            Guiyom.Render_Commands.Inset_Round_Rect
      then
        dark_fill := command.rr_fill_color;
        found_dark := True;
      end if;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       found_light and then found_dark and then
       light_one_fill =
         (light_theme.palette.selection_bg) and then
       dark_fill =
         (dark_theme.palette.selection_bg),
       "Tab_View selected header must use the effective Theme selection role.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Render_Resources.length (light_two_batch.paragraph_resources) = 1,
       "Scale-2 Tab_View must retain one visible logical header paragraph.");

    cleanup;
    status := Guiyom.Text_Layout_Provider.release (provider.all);
    if status /= Clair.Status.OK then
      raise Program_Error with "Tab_View reference typography release failed";
    end if;
    provider := null;
  exception
    when others =>
      cleanup;
      if provider /= null then
        status := Guiyom.Text_Layout_Provider.release (provider.all);
        provider := null;
      end if;
      raise;
  end test_theme_and_logical_scale;

  procedure test_interaction_keyboard_and_header_states
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe;
    tab : Guiyom.Widget.Tab_View.Tab_View_Access :=
      Guiyom.Widget.Tab_View.create;
    widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(tab);
    batch : Guiyom.Render_Commands.Batch;
    motion : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion,
       motion => (x => 40, y => 10),
       others => <>);
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 40, y => 10, which => Guiyom.Events.Left, others => <>), others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 40, y => 10, which => Guiyom.Events.Left, others => <>), others => <>);
    reset : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Input_Reset, others => <>);
    key : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key => (logical_key => (standard => Guiyom.Events.Standard_Right,
                               others => <>), others => <>), others => <>);
    hovered_seen : Boolean := False;
    pressed_seen : Boolean := False;
    focus_seen : Boolean := False;
    theme : constant Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
  begin
    root.all.add_child (widget);
    for i in 1 .. 4 loop
      tab.add_page ("Tab" & i'image, new_page);
    end loop;
    tab.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.finite_limit (64)),
        vertical => (minimum => 0, maximum => Guiyom.finite_limit (100))));
    tab.arrange ((x => 0, y => 0, width => 64, height => 100));

    widget.all.dispatch_event (Guiyom.Events.Mouse_Motion, motion'access);
    widget.all.draw (batch);
    for command of batch.commands loop
      if command.action in Guiyom.Render_Commands.Round_Rect |
                            Guiyom.Render_Commands.Inset_Round_Rect and then
         command.rr_fill_color =
           (theme.palette.control_bg(Guiyom.Theme.Hovered))
      then
        hovered_seen := True;
      end if;
    end loop;
    Guiyom.Render_Commands.clear (batch);
    Clair.Test.Assertions.assert_true
      (reporter, hovered_seen,
       "Hovering a non-selected tab must publish Hovered Theme feedback.");

    widget.all.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
    widget.all.draw (batch);
    for command of batch.commands loop
      if command.action in Guiyom.Render_Commands.Round_Rect |
                            Guiyom.Render_Commands.Inset_Round_Rect and then
         command.rr_fill_color =
           (theme.palette.control_bg(Guiyom.Theme.Pressed))
      then
        pressed_seen := True;
      elsif command.action in Guiyom.Render_Commands.Round_Rect |
                            Guiyom.Render_Commands.Inset_Round_Rect and then
            command.rr_fill_color = Guiyom.COLOR_TRANSPARENT and then
            command.rr_border_color =
              (theme.palette.focus_ring) and then
            command.rry < 0 and then command.rr_border_width > 0
      then
        focus_seen := True;
      end if;
    end loop;
    Guiyom.Render_Commands.clear (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       tab.is_focused and then not tab.is_focus_visible and then
       pressed_seen and then not focus_seen,
       "Pointer header press must focus Tab_View and preserve pressed feedback without exposing the keyboard focus ring.");

    focus_seen := False;
    Guiyom.Widget.Tester.request_root_probe_focus_for_test
      (root, widget, show_indicator => True);
    widget.all.draw (batch);
    for command of batch.commands loop
      if command.action in Guiyom.Render_Commands.Round_Rect |
                            Guiyom.Render_Commands.Inset_Round_Rect and then
         command.rr_fill_color = Guiyom.COLOR_TRANSPARENT and then
         command.rr_border_color = theme.palette.focus_ring and then
         command.rry < 0 and then command.rr_border_width > 0
      then
        focus_seen := True;
      end if;
    end loop;
    Guiyom.Render_Commands.clear (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       tab.is_focused and then tab.is_focus_visible and then focus_seen,
       "Keyboard-visible focus on the same Tab_View must restore the external focus ring without changing semantic focus.");

    widget.all.dispatch_event (Guiyom.Events.Input_Reset, reset'access);
    widget.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Release, release'access);
    Clair.Test.Assertions.assert_true
      (reporter, tab.get_selected_index = 1,
       "Input reset must cancel a pending header activation.");

    widget.all.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
    widget.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Release, release'access);
    Clair.Test.Assertions.assert_true
      (reporter, tab.get_selected_index = 2,
       "Matching header press/release must select that page exactly once.");

    key.key.logical_key.standard := Guiyom.Events.Standard_Space;
    widget.all.dispatch_event (Guiyom.Events.Key_Press, key'access);
    Clair.Test.Assertions.assert_true
      (reporter, not tab.is_focus_visible,
       "Unhandled Tab_View key must preserve hidden indication.");
    key.key.logical_key.standard := Guiyom.Events.Standard_Right;
    widget.all.dispatch_event (Guiyom.Events.Key_Press, key'access);
    Clair.Test.Assertions.assert_true
      (reporter, tab.is_focus_visible,
       "Accepted Tab_View navigation must reveal focus.");
    Clair.Test.Assertions.assert_true (reporter, tab.get_selected_index = 3,
      "Right must select the next tab without wrap.");
    key.key.logical_key.standard := Guiyom.Events.Standard_End;
    widget.all.dispatch_event (Guiyom.Events.Key_Press, key'access);
    Guiyom.Widget.Tester.request_root_probe_focus_for_test
      (root, widget, show_indicator => False);
    widget.all.dispatch_event (Guiyom.Events.Key_Press, key'access);
    Clair.Test.Assertions.assert_true
      (reporter, tab.is_focus_visible,
       "Accepted Tab endpoint must reveal without changing selection.");
    Clair.Test.Assertions.assert_true (reporter, tab.get_selected_index = 4,
      "End and repeated boundary navigation must remain on the final tab.");
    key.key.logical_key.standard := Guiyom.Events.Standard_Home;
    widget.all.dispatch_event (Guiyom.Events.Key_Press, key'access);
    key.key.logical_key.standard := Guiyom.Events.Standard_Left;
    widget.all.dispatch_event (Guiyom.Events.Key_Press, key'access);
    Clair.Test.Assertions.assert_true (reporter, tab.get_selected_index = 1,
      "Home then Left at the boundary must remain on the first tab.");

    destroy_widget (root);
    tab := null;
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      destroy_widget (root);
      tab := null;
      raise;
  end test_interaction_keyboard_and_header_states;

  procedure test_focus_repair_and_unrelated_focus
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe;
    tab : Guiyom.Widget.Tab_View.Tab_View_Access :=
      Guiyom.Widget.Tab_View.create;
    tab_widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(tab);
    first_page : constant Guiyom.Widget.Widget_Access := new_page;
    second_page : constant Guiyom.Widget.Widget_Access := new_page;
    inside : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Inside");
    inside_widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(inside);
    unrelated : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Other");
    unrelated_widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(unrelated);
    detached : Guiyom.Widget.Widget_Access := null;
  begin
    first_page.all.add_child (inside_widget);
    root.all.add_child (tab_widget);
    root.all.add_child (unrelated_widget);
    tab.add_page ("One", first_page);
    tab.add_page ("Two", second_page);

    Guiyom.Widget.Tester.request_root_probe_focus_for_test
      (root, inside_widget);
    Clair.Test.Assertions.assert_true (reporter, inside_widget.all.is_focused,
      "The selected page descendant must be able to own Window focus.");
    tab.set_selected_index (2);
    Clair.Test.Assertions.assert_true
      (reporter, tab.is_focused and then not inside_widget.all.is_focused,
       "Switching away from the focused page must redirect focus to Tab_View.");

    Guiyom.Widget.Tester.request_root_probe_focus_for_test
      (root, unrelated_widget);
    tab.set_selected_index (1);
    Clair.Test.Assertions.assert_true
      (reporter, unrelated_widget.all.is_focused and then not tab.is_focused,
       "Programmatic selection must not steal unrelated Window focus.");

    Guiyom.Widget.Tester.request_root_probe_focus_for_test
      (root, inside_widget);
    detached := tab.detach_page (1);
    Clair.Test.Assertions.assert_true
      (reporter,
       tab.is_focused and then not inside_widget.all.is_focused and then
       detached = first_page,
       "Detaching a focused page subtree must repair focus before ownership " &
       "returns.");
    destroy_widget (detached);

    destroy_widget (root);
    tab := null;
  exception
    when others =>
      destroy_widget (detached);
      destroy_widget (root);
      tab := null;
      raise;
  end test_focus_repair_and_unrelated_focus;

  procedure test_focus_reentry_keeps_selection_coherent
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe;
    tab : Tracking_Tab_View_Access := new Tracking_Tab_View;
    widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(tab);
    first  : constant Guiyom.Widget.Widget_Access := new_page;
    second : constant Guiyom.Widget.Widget_Access := new_page;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 40, y => 10, which => Guiyom.Events.Left, others => <>),
       others => <>);
    reset : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Input_Reset, others => <>);
  begin
    tab.set_focusable (True);
    root.all.add_child (widget);
    tab.add_page ("One", first);
    tab.add_page ("Two", second);
    tab.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.finite_limit (64)),
        vertical => (minimum => 0, maximum => Guiyom.finite_limit (100))));
    tab.arrange ((x => 0, y => 0, width => 64, height => 100));

    tab.focus_reenter_index := 2;
    widget.all.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       tab.is_focused and then tab.get_selected_index = 2 and then
       not first.all.is_visible and then second.all.is_visible and then
       tab.selection_changes = 2,
       "Focus_In reentry must observe and publish one coherent Tab_View " &
       "selection transition.");
    widget.all.dispatch_event (Guiyom.Events.Input_Reset, reset'access);

    destroy_widget (root);
    tab := null;
  exception
    when others =>
      destroy_widget (root);
      tab := null;
      raise;
  end test_focus_reentry_keeps_selection_coherent;

  procedure test_large_overflow_reveal_wheel_and_clamp
    (reporter : in out Clair.Test.Reporter.Context)
  is
    tab : Guiyom.Widget.Tab_View.Tab_View_Access :=
      Guiyom.Widget.Tab_View.create;
    widget : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(tab);
    first : constant Counting_Widget_Access := new Counting_Widget;
    last  : Counting_Widget_Access := null;
    batch : Guiyom.Render_Commands.Batch;
    wheel : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Wheel,
       wheel => (unit => Guiyom.Events.Scroll_Lines,
                 x => 1, y => 10, delta_x => 0, delta_y => -1), others => <>);
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 10, which => Guiyom.Events.Left, others => <>), others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 1, y => 10, which => Guiyom.Events.Left, others => <>), others => <>);
    selected_visible : Boolean := False;
    headers_drawn : Natural := 0;
    detached : Guiyom.Widget.Widget_Access := null;
    added : constant Guiyom.Widget.Widget_Access := new_page;
    theme : constant Guiyom.Theme.Definition := Guiyom.Theme.default_definition;

    procedure observe_headers is
    begin
      selected_visible := False;
      headers_drawn := 0;
      for command of batch.commands loop
        if command.action in Guiyom.Render_Commands.Round_Rect |
                            Guiyom.Render_Commands.Inset_Round_Rect then
          headers_drawn := headers_drawn + 1;
          if command.rr_fill_color =
               (theme.palette.selection_bg) and then
             command.rrx >= 0 and then command.rrx < 64
          then
            selected_visible := True;
          end if;
        end if;
      end loop;
    end observe_headers;
  begin
    tab.add_page ("1", Guiyom.Widget.Widget_Access(first));
    for i in 2 .. 127 loop
      tab.add_page ("T" & i'image, new_page);
    end loop;
    last := new Counting_Widget;
    tab.add_page ("128", Guiyom.Widget.Widget_Access(last));
    tab.set_selected_index (128);
    tab.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.finite_limit (64)),
        vertical => (minimum => 0, maximum => Guiyom.finite_limit (100))));
    tab.arrange ((x => 0, y => 0, width => 64, height => 100));
    tab.draw (batch);
    observe_headers;
    Clair.Test.Assertions.assert_true
      (reporter, selected_visible and then headers_drawn <= 2 and then
       first.measure_count = 0 and then last.measure_count = 1 and then
       first.draw_count = 0 and then last.draw_count = 1,
       "Large Tab_View must reveal the selected tail tab while touching only " &
       "visible headers and selected page content.");
    Guiyom.Render_Commands.clear (batch);

    tab.set_page_title (128, "A much longer selected tab title");
    tab.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.finite_limit (64)),
        vertical => (minimum => 0, maximum => Guiyom.finite_limit (100))));
    tab.arrange ((x => 0, y => 0, width => 64, height => 100));
    tab.draw (batch);
    observe_headers;
    Clair.Test.Assertions.assert_true
      (reporter, selected_visible and then tab.get_selected_index = 128,
       "Title replacement must recompute overflow and keep selection visible.");
    Guiyom.Render_Commands.clear (batch);

    detached := tab.detach_page (128);
    destroy_widget (detached);
    last := null;
    tab.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.finite_limit (64)),
        vertical => (minimum => 0, maximum => Guiyom.finite_limit (100))));
    tab.arrange ((x => 0, y => 0, width => 64, height => 100));
    tab.draw (batch);
    observe_headers;
    Clair.Test.Assertions.assert_true
      (reporter, selected_visible and then tab.get_selected_index = 127,
       "Selected-page detach must repair overflow to the predecessor tab.");
    Guiyom.Render_Commands.clear (batch);

    tab.add_page ("Added tail", added);
    tab.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.finite_limit (64)),
        vertical => (minimum => 0, maximum => Guiyom.finite_limit (100))));
    tab.arrange ((x => 0, y => 0, width => 64, height => 100));
    tab.draw (batch);
    observe_headers;
    Clair.Test.Assertions.assert_true
      (reporter,
       selected_visible and then tab.get_selected_index = 127 and then
       tab.get_page_count = 128,
       "Adding an offscreen tail tab must preserve and reveal current " &
       "selection.");
    Guiyom.Render_Commands.clear (batch);

    widget.all.dispatch_event (Guiyom.Events.Mouse_Wheel, wheel'access);
    widget.all.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
    widget.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Release, release'access);
    Clair.Test.Assertions.assert_true
      (reporter, tab.get_selected_index < 127,
       "Header wheel movement must expose and hit-test earlier offscreen " &
       "tabs.");

    tab.arrange ((x => 0, y => 0, width => 5_000, height => 100));
    widget.all.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
    widget.all.dispatch_event
      (Guiyom.Events.Mouse_Button_Release, release'access);
    Clair.Test.Assertions.assert_true
      (reporter, tab.get_selected_index = 1,
       "A widened viewport must clamp overflow offset back to the first tab.");

    destroy_widget (widget);
    tab := null;
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      destroy_widget (detached);
      destroy_widget (widget);
      tab := null;
      raise;
  end test_large_overflow_reveal_wheel_and_clamp;

  procedure test_repeated_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    tab    : Guiyom.Widget.Tab_View.Tab_View_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    first  : Guiyom.Widget.Widget_Access := null;
    second : Guiyom.Widget.Widget_Access := null;
  begin
    for iteration in 1 .. 32 loop
      tab    := Guiyom.Widget.Tab_View.create;
      widget := Guiyom.Widget.Widget_Access(tab);
      first  := new_page;
      second := new_page;
      tab.add_page ("One", first);
      tab.add_page ("Two", second);

      Guiyom.Widget.destroy (widget);
      Clair.Test.Assertions.assert_true
        (reporter,
         widget = null,
         "Tab_View destroy must reclaim the owned page hierarchy.");

      tab := null;
      first := null;
      second := null;
    end loop;
  exception
    when others =>
      destroy_widget (widget);
      raise;
  end test_repeated_lifecycle;

  procedure test_attached_label_quarantine_preserves_pages
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Detach_Fixture;
    label : Guiyom.Widget.Label.Label_Access := null;
    first : Guiyom.Widget.Widget_Access := null;
    second : Guiyom.Widget.Widget_Access;
    before : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    after_first : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    after_second : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    refs : Natural;
    failures : Natural := 0;
  begin
    start_detach_fixture (fixture, with_layouts => True);
    label := Guiyom.Widget.Label.create ("quarantined tab page");
    first := Guiyom.Widget.Widget_Access(label);
    second := new_page;
    fixture.tab.add_page ("First title", first);
    fixture.tab.add_page ("Second title", second);
    fixture.tab.measure (DETACH_CONSTRAINTS);
    before := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    label.set_font_size (Guiyom.Fonts.XX_Large);
    Guiyom.Text_Layout.Reference_Provider.fail_destroy_on
      (before.destroy_attempts + 1, raise_storage => True);
    begin
      label.measure (DETACH_CONSTRAINTS);
    exception
      when Storage_Error => failures := failures + 1;
    end;
    Guiyom.Text_Layout.Reference_Provider.fail_destroy_on (0);
    refs := Guiyom.Widget.Tester.active_reference_count_for_test
      (fixture.tab.all);
    for attempt in 1 .. 2 loop
      begin
        Guiyom.Widget.finalize (label.all);
      exception
        when Program_Error => failures := failures + 1;
      end;
      if attempt = 1 then
        after_first := Guiyom.Text_Layout.Reference_Provider.diagnostics;
      end if;
    end loop;
    after_second := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter, failures = 3 and then fixture.tab.get_page_count = 2 and then
       fixture.tab.get_selected_index = 1 and then
       fixture.tab.get_page_title (1) = "First title" and then
       fixture.tab.get_page_title (2) = "Second title" and then
       first.is_visible and then not second.is_visible and then
       Guiyom.Widget.Tester.has_child_for_test (fixture.tab.all, first) and then
       first.get_parent = Guiyom.Widget.Widget_Access(fixture.tab) and then
       boundary_of (first) = fixture.root and then
       Guiyom.Widget.Tester.active_reference_count_for_test
         (fixture.tab.all) = refs and then
       Guiyom.Widget.Label.Tester.layout_factory_for_test (label.all) =
         Guiyom.Text_Layout.Reference_Provider.get_factory and then
       after_second.destroy_attempts = after_first.destroy_attempts and then
       after_second.provider_references = after_first.provider_references and
       then Guiyom.Widget.Tab_View.Tester.admission_clear_for_test
         (fixture.tab.all),
       "Rejected page finalization preserves pages, titles, selection, " &
       "both topology links, boundary, factory and parent retain balance.");
    Guiyom.Widget.Label.Tester.settle_reference_cleanup_failure_for_test
      (label.all);
    destroy_widget (first);
    label := null;
    Clair.Test.Assertions.assert_true
      (reporter, fixture.tab.get_page_count = 1 and then
       fixture.tab.get_selected_index = 1 and then second.is_visible,
       "Explicit fixture recovery resumes one coherent page removal.");
    finish_detach_fixture (fixture);
  exception
    when others =>
      Guiyom.Text_Layout.Reference_Provider.fail_destroy_on (0);
      if label /= null then
        Guiyom.Widget.Label.Tester.settle_reference_cleanup_failure_for_test
          (label.all);
      end if;
      finish_detach_fixture (fixture);
      raise;
  end test_attached_label_quarantine_preserves_pages;

  procedure test_header_cleanup_quarantine_preserves_pages
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Detach_Fixture;
    first : Guiyom.Widget.Widget_Access;
    second : Guiyom.Widget.Widget_Access;
    detached : Guiyom.Widget.Widget_Access := null;
    batch : Guiyom.Render_Commands.Batch;
    before : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    after : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    present : Boolean;
    quarantined : Boolean;
    factory : Guiyom.Text_Layout_Factory.Factory_Access;
    failures : Natural;
  begin
    for consume in Boolean loop
      for raising in Boolean loop
        failures := 0;
        start_detach_fixture (fixture, with_layouts => True);
        first := new_page;
        second := new_page;
        fixture.tab.add_page ("First", first);
        fixture.tab.add_page ("Second", second);
        fixture.tab.measure (DETACH_CONSTRAINTS);
        fixture.tab.arrange ((0, 0, 240, 160));
        before := Guiyom.Text_Layout.Reference_Provider.diagnostics;
        Guiyom.Text_Layout.Reference_Provider.fail_destroy_on
          (before.destroy_attempts + 1, raise_storage => raising,
           consume_layout => consume);
        begin
          detached := fixture.tab.detach_page (1);
        exception
          when Storage_Error =>
            if not raising then
              raise;
            end if;
            failures := failures + 1;
          when Program_Error =>
            if raising then
              raise;
            end if;
            failures := failures + 1;
        end;
        Guiyom.Text_Layout.Reference_Provider.fail_destroy_on (0);
        for operation in 1 .. 3 loop
          begin
            case operation is
              when 1 => detached := fixture.tab.detach_page (1);
              when 2 => fixture.tab.draw (batch);
              when 3 => fixture.tab.measure (DETACH_CONSTRAINTS);
            end case;
          exception
            when Program_Error => failures := failures + 1;
          end;
        end loop;
        -- Layout_Access is by-copy. A raising destruction wrapper cannot
        -- publish a cleared pointer even when the factory consumed its object.
        Guiyom.Widget.Tab_View.Tester.capture_header_owner_for_test
          (fixture.tab.all, 1, present, quarantined, factory);
        after := Guiyom.Text_Layout.Reference_Provider.diagnostics;
        Clair.Test.Assertions.assert_true
          (reporter, failures = 4 and then detached = null and then
           present and then quarantined and then factory =
             Guiyom.Text_Layout.Reference_Provider.get_factory and then
           fixture.tab.get_page_count = 2 and then
           fixture.tab.get_selected_index = 1 and then
           fixture.tab.get_page_title (1) = "First" and then
           first.is_visible and then not second.is_visible and then
           first.get_parent = Guiyom.Widget.Widget_Access(fixture.tab) and then
           boundary_of (first) = fixture.root and then
           Guiyom.Widget.Tester.has_child_for_test
             (fixture.tab.all, first) and then
           after.destroy_attempts = before.destroy_attempts + 1 and then
           after.compute_attempts = before.compute_attempts and then
           after.create_attempts = before.create_attempts and then
           after.live_layouts =
             before.live_layouts - Boolean'pos (consume) and then
           after.consumed_destroy_failures = Boolean'pos (consume) and then
           after.predestructive_destroy_failures =
             Boolean'pos (not consume) and then
           Guiyom.Widget.Tab_View.Tester.admission_clear_for_test
             (fixture.tab.all),
           "Header failure preserves page ownership and admission " &
           "metadata; repeated detach, measure and draw never retry the slot.");
        Guiyom.Widget.Tab_View.Tester.settle_reference_header_failure_for_test
          (fixture.tab.all, 1);
        Guiyom.Render_Commands.clear (batch);
        detached := fixture.tab.detach_page (1);
        destroy_widget (detached);
        finish_detach_fixture (fixture);
        after := Guiyom.Text_Layout.Reference_Provider.diagnostics;
        Clair.Test.Assertions.assert_true
          (reporter, after.live_layouts = 0 and then
           after.live_paragraph_resources = 0 and then
           after.provider_references = 0,
           "Proven fixture header settlement restores resource baseline.");
      end loop;
    end loop;
  exception
    when others =>
      Guiyom.Text_Layout.Reference_Provider.fail_destroy_on (0);
      if fixture.tab /= null then
        Guiyom.Widget.Tab_View.Tester.settle_reference_header_failure_for_test
          (fixture.tab.all, 1);
      end if;
      Guiyom.Render_Commands.clear (batch);
      destroy_widget (detached);
      finish_detach_fixture (fixture);
      raise;
  end test_header_cleanup_quarantine_preserves_pages;

  procedure test_retirement_prepare_preserves_page_state
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Detach_Fixture;
    first : Guiyom.Widget.Widget_Access;
    second : Retirement_Probe_Access;
    second_widget : Guiyom.Widget.Widget_Access;
    detached : Guiyom.Widget.Widget_Access := null;
    failed : Boolean;
  begin
    for index in 1 .. 2 loop
      start_detach_fixture (fixture);
      first := new_page;
      second := new Retirement_Probe;
      second_widget := Guiyom.Widget.Widget_Access(second);
      fixture.tab.add_page ("Selected", first);
      fixture.tab.add_page ("Hidden", second_widget);
      second.fail_next := True;
      failed := False;
      begin
        detached := fixture.tab.detach_page (index);
      exception
        when Constraint_Error => failed := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, failed and then detached = null and then
         fixture.tab.get_page_count = 2 and then
         fixture.tab.get_selected_index = 1 and then
         fixture.tab.get_page_title (1) = "Selected" and then
         fixture.tab.get_page_title (2) = "Hidden" and then
         first.is_visible and then not second.is_visible and then
         second.observed_parent = Guiyom.Widget.Widget_Access(fixture.tab)
         and then second.observed_boundary = fixture.root and then
         boundary_of (second_widget) = fixture.root and then
         Guiyom.Widget.Tester.has_child_for_test
           (fixture.tab.all, second_widget) and then
         Guiyom.Widget.Tab_View.Tester.admission_clear_for_test
           (fixture.tab.all),
         "Child and successor retirement failures leave page/visibility " &
         "state unchanged and execute against the old attached boundary.");
      detached := fixture.tab.detach_page (index);
      destroy_widget (detached);
      finish_detach_fixture (fixture);
    end loop;
  exception
    when others =>
      destroy_widget (detached);
      finish_detach_fixture (fixture);
      raise;
  end test_retirement_prepare_preserves_page_state;

  procedure test_boundary_failure_preserves_page_metadata
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Detach_Fixture;
    first : Guiyom.Widget.Widget_Access;
    second : Guiyom.Widget.Widget_Access;
    sibling : Guiyom.Widget.Widget_Access;
    grandchild : Guiyom.Widget.Widget_Access;
    failing_child : Guiyom.Widget.Widget_Access;
    detached : Guiyom.Widget.Widget_Access := null;
    failed : Boolean := False;
  begin
    start_detach_fixture (fixture);
    first := new_page;
    sibling := new_page;
    grandchild := new_page;
    failing_child :=
      Guiyom.Widget.Tab_View.Tester.create_boundary_failure_probe;
    sibling.add_child (grandchild);
    first.add_child (sibling);
    first.add_child (failing_child);
    second := new_page;
    fixture.tab.add_page ("Boundary", first);
    fixture.tab.add_page ("Successor", second);
    Guiyom.Widget.Tab_View.Tester.fail_next_boundary_invalidation_for_test
      (failing_child.all);
    begin
      detached := fixture.tab.detach_page (1);
    exception
      when Constraint_Error => failed := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, failed and then detached = null and then
       fixture.tab.get_page_count = 2 and then
       fixture.tab.get_selected_index = 1 and then
       fixture.tab.get_page_title (1) = "Boundary" and then
       fixture.tab.get_page_title (2) = "Successor" and then
       first.is_visible and then not second.is_visible and then
       first.get_parent = Guiyom.Widget.Widget_Access(fixture.tab) and then
       boundary_of (first) = fixture.root and then
       boundary_of (sibling) = fixture.root and then
       boundary_of (grandchild) = fixture.root and then
       boundary_of (failing_child) = fixture.root and then
       sibling.get_parent = first and then grandchild.get_parent = sibling
       and then failing_child.get_parent = first and then
       Guiyom.Widget.Tester.has_child_for_test (fixture.tab.all, first) and then
       Guiyom.Widget.Tab_View.Tester.admission_clear_for_test (fixture.tab.all),
       "Failed descendant target invalidation restores the entire subtree " &
       "without committing the parent vector or Tab_View page metadata.");
    detached := fixture.tab.detach_page (1);
    Clair.Test.Assertions.assert_true
      (reporter, detached = first and then first.get_parent = null and then
       boundary_of (first) = first and then
       boundary_of (sibling) = first and then
       boundary_of (grandchild) = first and then
       boundary_of (failing_child) = first and then
       fixture.tab.get_page_count = 1 and then
       fixture.tab.get_selected_index = 1 and then second.is_visible,
       "A later ordinary detach commits both sides after successful prepare.");
    destroy_widget (detached);
    finish_detach_fixture (fixture);
  exception
    when others =>
      destroy_widget (detached);
      finish_detach_fixture (fixture);
      raise;
  end test_boundary_failure_preserves_page_metadata;

  procedure test_attach_rollback_preserves_page_metadata
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Detach_Fixture;
    first : Guiyom.Widget.Widget_Access;
    candidate : Guiyom.Widget.Widget_Access := null;
    failed : Boolean := False;
  begin
    start_detach_fixture (fixture);
    first := new_page;
    fixture.tab.add_page ("Existing", first);
    candidate := Guiyom.Widget.Tab_View.Tester.create_boundary_failure_probe;
    Guiyom.Widget.Tab_View.Tester.fail_next_boundary_invalidation_for_test
      (candidate.all);
    begin
      fixture.tab.add_page ("Uncommitted", candidate);
    exception
      when Constraint_Error => failed := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, failed and then fixture.tab.get_page_count = 1 and then
       fixture.tab.get_selected_index = 1 and then
       fixture.tab.get_page_title (1) = "Existing" and then first.is_visible
       and then candidate.get_parent = null and then
       boundary_of (candidate) = candidate and then
       Guiyom.Widget.Tester.child_count_for_test (fixture.tab.all) = 1 and then
       not Guiyom.Widget.Tester.has_child_for_test (fixture.tab.all, candidate)
       and then Guiyom.Widget.Tab_View.Tester.admission_clear_for_test
         (fixture.tab.all),
       "Late attachment failure removes only uncommitted page metadata " &
       "and preserves the selected existing page and both boundaries.");
    fixture.tab.add_page ("Recovered", candidate);
    Clair.Test.Assertions.assert_true
      (reporter, fixture.tab.get_page_count = 2 and then
       fixture.tab.get_selected_index = 1 and then
       fixture.tab.get_page_title (2) = "Recovered" and then
       not candidate.is_visible and then
       boundary_of (candidate) = fixture.root,
       "A later ordinary attach succeeds with clear admission metadata.");
    candidate := null;
    finish_detach_fixture (fixture);
  exception
    when others =>
      destroy_widget (candidate);
      finish_detach_fixture (fixture);
      raise;
  end test_attach_rollback_preserves_page_metadata;

  procedure test_container_detach_metadata_commit
    (reporter : in out Clair.Test.Reporter.Context)
  is
    parent : Guiyom.Widget.Widget_Access := null;
    detached : Guiyom.Widget.Widget_Access := null;
    loose_child : Guiyom.Widget.Widget_Access := null;
    first : Counting_Widget_Access;
    second : Counting_Widget_Access;
    batch : Guiyom.Render_Commands.Batch;
  begin
    for kind in 1 .. 5 loop
      case kind is
        when 1 => parent := new Test_Box;
        when 2 => parent := Guiyom.Widget.Widget_Access
          (Guiyom.Widget.Layout.Grid.create);
        when 3 => parent := Guiyom.Widget.Widget_Access
          (Guiyom.Widget.Layout.Stack.create);
        when 4 => parent := Guiyom.Widget.Widget_Access
          (Guiyom.Widget.Expander.create ("Detach metadata"));
        when 5 => parent := Guiyom.Widget.Widget_Access
          (Guiyom.Widget.Split_Pane.create
             (Guiyom.Widget.Split_Pane.Horizontal, 80));
      end case;
      first := new Counting_Widget;
      loose_child := Guiyom.Widget.Widget_Access(first);
      case kind is
        when 2 => Guiyom.Widget.Layout.Grid.Object(parent.all).add_cell
          (loose_child, 1, 1);
        when 4 => Guiyom.Widget.Expander.Object(parent.all).set_content
          (loose_child);
        when others => parent.add_child (loose_child);
      end case;
      loose_child := null;
      if kind = 3 then
        Guiyom.Widget.Layout.Stack.Object(parent.all).set_visible_child
          (Guiyom.Widget.Widget_Access(first));
      elsif kind = 4 then
        Guiyom.Widget.Expander.Object(parent.all).set_expanded (True);
      end if;
      if kind /= 4 then
        second := new Counting_Widget;
        loose_child := Guiyom.Widget.Widget_Access(second);
        if kind = 2 then
          Guiyom.Widget.Layout.Grid.Object(parent.all).add_cell
            (loose_child, 3, 2);
        else
          parent.add_child (loose_child);
        end if;
        loose_child := null;
        if kind = 1 then
          Test_Box(parent.all).set_child_grow_weight
            (Guiyom.Widget.Widget_Access(second), 7);
        end if;
      end if;
      parent.remove_child (Guiyom.Widget.Widget_Access(first));
      detached := Guiyom.Widget.Widget_Access(first);
      Clair.Test.Assertions.assert_true
        (reporter, detached.get_parent = null and then
         not Guiyom.Widget.Tester.has_child_for_test (parent.all, detached),
         "Every concrete container commits both sides of ordinary detach.");
      if kind = 4 then
        second := new Counting_Widget;
        loose_child := Guiyom.Widget.Widget_Access(second);
        Guiyom.Widget.Expander.Object(parent.all).set_content (loose_child);
        loose_child := null;
      end if;
      parent.measure (DETACH_CONSTRAINTS);
      parent.arrange ((0, 0, 240, 160));
      parent.draw (batch);
      if kind = 1 then
        Clair.Test.Assertions.assert_true
          (reporter, Test_Box(parent.all).get_child_grow_weight
             (Guiyom.Widget.Widget_Access(second)) = 7,
           "Box removal keeps survivor options aligned with the child vector.");
      elsif kind = 3 then
        Clair.Test.Assertions.assert_true
          (reporter, first.draw_count = 0 and then second.draw_count = 0,
           "Stack removal clears its detached active-child presentation.");
        Guiyom.Widget.Layout.Stack.Object(parent.all).set_visible_child
          (Guiyom.Widget.Widget_Access(second));
        parent.draw (batch);
        Clair.Test.Assertions.assert_true
          (reporter, second.draw_count = 1,
           "Stack may select the surviving child after detach.");
      elsif kind = 5 then
        Clair.Test.Assertions.assert_true
          (reporter, second.get_geometry = (0, 0, 240, 160),
           "Split_Pane removal clears the divider and fills the sole pane.");
      end if;
      Clair.Test.Assertions.assert_true
        (reporter, first.measure_count = 0 and then first.draw_count = 0 and
         then second.measure_count = 1,
         "Concrete container metadata must not retain the detached child.");
      Guiyom.Render_Commands.clear (batch);
      destroy_widget (detached);
      destroy_widget (parent);
    end loop;
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      destroy_widget (loose_child);
      destroy_widget (detached);
      destroy_widget (parent);
      raise;
  end test_container_detach_metadata_commit;

  procedure test_keyboard_selection_focus_reentry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : aliased Guiyom.Widget.Widget_Access := null;
    tab : Tracking_Tab_View_Access := null;
    other : Guiyom.Widget.Widget_Access := null;
    seen : aliased Boolean := False;
    key : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key => (logical_key =>
                 (standard => Guiyom.Events.Standard_Right, others => <>),
               others => <>), others => <>);
  begin
    for mode in 0 .. 2 loop
      root := Guiyom.Widget.Tester.create_root_endpoint_probe;
      tab := new Tracking_Tab_View;
      tab.set_focusable (True);
      root.add_child (Guiyom.Widget.Widget_Access(tab));
      tab.add_page ("One", new_page);
      tab.add_page ("Two", new_page);
      other := Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Button.create ("Other"));
      root.add_child (other);
      Guiyom.Widget.Tester.request_root_probe_focus_for_test
        (root, Guiyom.Widget.Widget_Access(tab), show_indicator => False);
      seen := False;
      tab.indicator_seen := seen'unchecked_access;
      if mode < 2 then
        tab.focus_root := root;
        tab.focus_target := other;
        tab.return_focus := mode = 1;
      else
        tab.destroy_root := root'unchecked_access;
      end if;
      tab.dispatch_event (Guiyom.Events.Key_Press, key'access);
      Clair.Test.Assertions.assert_true
        (reporter, seen, "Tab callback sees committed keyboard indication.");
      if mode = 2 then
        tab := null;
        other := null;
        Clair.Test.Assertions.assert_true
          (reporter, root = null, "Tab callback may destroy its root.");
      else
        Clair.Test.Assertions.assert_true
          (reporter, not tab.is_focus_visible and then
           (if mode = 0 then other.is_focused else tab.is_focused),
           "Late indicator settlement must preserve callback focus intent.");
        Guiyom.Widget.destroy (root);
        tab := null;
      end if;
    end loop;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin
          if root /= null then Guiyom.Widget.destroy (root); end if;
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end test_keyboard_selection_focus_reentry;

  procedure test_endpoint_reveals_scrolled_selection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe;
    tab : constant Tracking_Tab_View_Access := new Tracking_Tab_View;
    widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(tab);
    batch : Guiyom.Render_Commands.Batch;
    theme : constant Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    wheel : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Wheel,
       wheel => (unit => Guiyom.Events.Scroll_Lines,
                 x => 1, y => 10, delta_x => 0, delta_y => 100), others => <>);
    key : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key => (logical_key => (standard => Guiyom.Events.Standard_Home,
                               others => <>), others => <>), others => <>);
    changes : Natural;
    selected_seen, ring_seen : Boolean;

    procedure observe is
    begin
      selected_seen := False;
      ring_seen := False;
      widget.draw (batch);
      for command of batch.commands loop
        if command.action in Guiyom.Render_Commands.Round_Rect |
                             Guiyom.Render_Commands.Inset_Round_Rect and then
           command.rrx < 64 and then command.rrx + command.rrw > 0 and then
           command.rrw > 0 and then command.rrh > 0
        then
          if command.rr_fill_color = theme.palette.selection_bg then
            selected_seen := True;
          elsif command.rr_fill_color = Guiyom.COLOR_TRANSPARENT and then
                command.rr_border_color = theme.palette.focus_ring and then
                command.rr_border_width > 0 and then command.rry < 0
          then
            ring_seen := True;
          end if;
        end if;
      end loop;
      Guiyom.Render_Commands.clear (batch);
    end observe;
  begin
    tab.set_focusable (True);
    root.add_child (widget);
    for index in 1 .. 16 loop
      tab.add_page (index'image, new_page);
    end loop;
    tab.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.finite_limit (64)),
        vertical => (minimum => 0, maximum => Guiyom.finite_limit (100))));
    tab.arrange ((x => 0, y => 0, width => 64, height => 100));

    for tail in Boolean loop
      for arrow in Boolean loop
        for initially_visible in Boolean loop
          tab.set_selected_index ((if tail then 16 else 1));
          Guiyom.Widget.Tester.request_root_probe_focus_for_test
            (root, widget, show_indicator => initially_visible);
          wheel.wheel.delta_y := (if tail then -100 else 100);
          widget.dispatch_event (Guiyom.Events.Mouse_Wheel, wheel'access);
          observe;
          Clair.Test.Assertions.assert_true
            (reporter, not selected_seen and then not ring_seen,
             "Wheel fixture must move the selected endpoint outside the " &
             "viewport.");
          changes := tab.selection_changes;
          key.key.logical_key.standard :=
            (if tail then
               (if arrow then Guiyom.Events.Standard_Right
                else Guiyom.Events.Standard_End)
             else
               (if arrow then Guiyom.Events.Standard_Left
                else Guiyom.Events.Standard_Home));
          widget.dispatch_event (Guiyom.Events.Key_Press, key'access);
          observe;
          Clair.Test.Assertions.assert_true
            (reporter,
             tab.get_selected_index = (if tail then 16 else 1) and then
             tab.selection_changes = changes and then
             tab.is_focus_visible and then
             selected_seen and then ring_seen,
             "Accepted unchanged endpoint must reveal header and positive " &
             "ring geometry without a selection callback.");
        end loop;
      end loop;
    end loop;
    destroy_widget (root);
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      destroy_widget (root);
      raise;
  end test_endpoint_reveals_scrolled_selection;

  procedure test_structural_focus_preserves_indicator
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    tab : Tracking_Tab_View_Access;
    inside_probe : Focus_Counting_Widget_Access;
    before_out, before_in : Natural;
    first, inside : Guiyom.Widget.Widget_Access;
    detached : Guiyom.Widget.Widget_Access := null;
    batch : Guiyom.Render_Commands.Batch;
    focus_in : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
    focus_out : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_Out, others => <>);

    procedure check_ring (expected : Boolean) is
      seen : Boolean := False;
    begin
      tab.draw (batch);
      for command of batch.commands loop
        if command.action = Guiyom.Render_Commands.Round_Rect and then
           command.rr_fill_color = Guiyom.COLOR_TRANSPARENT and then
           command.rr_border_width > 0 and then command.rry < 0 and then
           command.rrw > 0 and then command.rrh > 0 and then
           command.rrx < 200 and then command.rrx + command.rrw > 0
        then
          seen := True;
        end if;
      end loop;
      Guiyom.Render_Commands.clear (batch);
      Clair.Test.Assertions.assert_true
        (reporter, tab.is_focus_visible = expected and then seen = expected,
         "Structural fallback must preserve retained indication and actual " &
         "selected-header ring geometry.");
    end check_ring;

    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear (batch);
      destroy_widget (detached);
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if initialized then
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    for detach in Boolean loop
      for inactive in Boolean loop
        for visible in Boolean loop
          window := Guiyom.Widget.Window.create
            (session'unchecked_access, (width => 200, height => 120),
             "Tab structural focus");
          tab := new Tracking_Tab_View;
          tab.set_focusable (True);
          first := new_page;
          inside_probe := new Focus_Counting_Widget;
          inside := Guiyom.Widget.Widget_Access(inside_probe);
          inside.set_focusable (True);
          first.add_child (inside);
          tab.add_page ("One", first);
          tab.add_page ("Two", new_page);
          window.add_child (Guiyom.Widget.Widget_Access(tab));
          window.set_visible (True);
          Guiyom.Widget.Window.Tester.dispatch_event_for_test
            (window, Guiyom.Events.Focus_In, focus_in'access);
          window.request_widget_focus (inside, show_indicator => visible);
          if inactive then
            Guiyom.Widget.Window.Tester.dispatch_event_for_test
              (window, Guiyom.Events.Focus_Out, focus_out'access);
          end if;
          before_out := inside_probe.focus_out_count;
          before_in := tab.focus_in_count;
          Clair.Test.Assertions.assert_true
            (reporter, before_out = (if inactive then 1 else 0) and then
             before_in = 0,
             "Native deactivation must deliver exactly one old Focus_Out " &
             "before structural repair.");
          if detach then
            detached := tab.detach_page (1);
          else
            tab.set_selected_index (2);
          end if;
          tab.measure
            ((horizontal =>
                (minimum => 0, maximum => Guiyom.finite_limit (200)),
              vertical =>
                (minimum => 0, maximum => Guiyom.finite_limit (120))));
          tab.arrange ((x => 0, y => 0, width => 200, height => 120));
          Clair.Test.Assertions.assert_true
            (reporter,
             Guiyom.Widget.Window.Presentation.focus_is_within
               (window, Guiyom.Widget.Widget_Access(tab)) and then
             not inside.is_focused and then tab.is_focused = (not inactive),
             "Page selection and detach must repair actual Window focus, " &
             "including while inactive.");
          Clair.Test.Assertions.assert_true
            (reporter,
             (if inactive then inside_probe.focus_out_count = before_out
              else inside_probe.focus_out_count <= before_out + 1) and then
             tab.focus_in_count = before_in + (if inactive then 0 else 1),
             "Structural repair must deliver one active transfer but no " &
             "duplicate old-out or premature new-in while inactive: " &
             "detach=" & detach'image & " inactive=" & inactive'image &
             " visible=" & visible'image & " in=" &
             tab.focus_in_count'image & " out=" &
             inside_probe.focus_out_count'image);
          check_ring (visible and then not inactive);
          before_in := tab.focus_in_count;
          if inactive then
            Guiyom.Widget.Window.Tester.dispatch_event_for_test
              (window, Guiyom.Events.Focus_In, focus_in'access);
          end if;
          Clair.Test.Assertions.assert_true
            (reporter,
             tab.focus_in_count =
               before_in + (if inactive then 1 else 0) and then
             (if inactive then inside_probe.focus_out_count = 1
              else inside_probe.focus_out_count <= 1),
             "Reactivation must deliver exactly one new Focus_In without " &
             "another old Focus_Out.");
          Clair.Test.Assertions.assert_true
            (reporter, tab.is_focused,
             "Native reactivation must restore the structural fallback " &
             "target.");
          check_ring (visible);
          destroy_widget (detached);
          Guiyom.Widget.Window.destroy (window);
        end loop;
      end loop;
    end loop;
    cleanup;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin
          cleanup;
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end test_structural_focus_preserves_indicator;

  type Handler_Chain_Tab is new Guiyom.Widget.Tab_View.Object with record
    changes : Natural := 0;
    chain_default : Boolean := False;
  end record;
  type Handler_Chain_Tab_Access is access all Handler_Chain_Tab;

  overriding procedure on_selection_changed (self : in out Handler_Chain_Tab) is
  begin
    self.changes := self.changes + 1;
    if self.chain_default then
      Guiyom.Widget.Tab_View.on_selection_changed(Guiyom.Widget.Tab_View.Object(self));
    end if;
  end on_selection_changed;

  procedure test_concrete_selection_handler
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Ada.Tags.Tag;
    use type System.Address;
    root : Guiyom.Widget.Widget_Access := Guiyom.Widget.Tester.create_root_endpoint_probe;
    tab : Guiyom.Widget.Tab_View.Tab_View_Access := Guiyom.Widget.Tab_View.create;
    detached : Guiyom.Widget.Widget_Access := null;
    context_a, context_b : aliased constant Natural := 0;
    calls_a, calls_b, locked_calls : Natural := 0;
    expected_index : Natural := 0;
    revision, root_revision : Interfaces.Unsigned_64;
    refs : Natural;
    rejected : Boolean := False;
    procedure require (condition : Boolean; message : String) is
    begin
      Clair.Test.Assertions.assert_true(reporter, condition, message);
      if not condition then raise Program_Error with message; end if;
    end require;
    procedure check_call
      (sender : access Guiyom.Widget.Tab_View.Object'class;
       data, expected_data : System.Address)
    is
    begin
      if Guiyom.Widget.Tester.boundary_owned_by_current_task_for_test(root.all) then
        locked_calls := locked_calls + 1;
      end if;
      require(Guiyom.Widget.Widget_Access(sender) = Guiyom.Widget.Widget_Access(tab) and then
        data = expected_data and then sender.get_selected_index = expected_index,
        "Concrete selection callback receives exact sender/context and committed selection");
    end check_call;
    procedure handler_a
      (sender : access Guiyom.Widget.Tab_View.Object'class; user_data : System.Address) is
    begin
      calls_a := calls_a + 1; check_call(sender, user_data, context_a'Address);
    end handler_a;
    procedure handler_b
      (sender : access Guiyom.Widget.Tab_View.Object'class; user_data : System.Address) is
    begin
      calls_b := calls_b + 1; check_call(sender, user_data, context_b'Address);
    end handler_b;
  begin
    root.add_child(Guiyom.Widget.Widget_Access(tab));
    require(tab.all'Tag = Guiyom.Widget.Tab_View.Object'Tag,
      "Selection handler operates on the genuine concrete Tab_View constructor");
    revision := Guiyom.Widget.Tester.layout_revision_for_test(tab.all);
    root_revision := Guiyom.Widget.Tester.layout_revision_for_test(root.all);
    refs := Guiyom.Widget.Tester.active_reference_count_for_test(tab.all);
    tab.set_selection_changed_handler(handler_a'unrestricted_access, context_a'Address);
    tab.set_selection_changed_handler(handler_a'unrestricted_access, context_a'Address);
    require(calls_a = 0 and then calls_b = 0 and then
      Interfaces."="(revision, Guiyom.Widget.Tester.layout_revision_for_test(tab.all)) and then
      Interfaces."="(root_revision, Guiyom.Widget.Tester.layout_revision_for_test(root.all)) and then
      Guiyom.Widget.Tester.active_reference_count_for_test(tab.all) = refs,
      "Registration is passive: no notification, layout revision or owned Widget hold");
    expected_index := 1;
    tab.add_page("One", new_page); tab.add_page("Two", new_page); tab.add_page("Three", new_page);
    require(calls_a = 1, "Only first addition changes semantic selection");
    tab.set_selected_index(1); tab.set_page_title(1, "Renamed");
    begin tab.set_selected_index(4);
    exception when Constraint_Error => rejected := True; end;
    require(rejected and then calls_a = 1 and then tab.get_selected_index = 1,
      "Equal selection, title mutation and rejected index emit no selection callback");
    expected_index := 2; tab.set_selected_index(2);
    require(calls_a = 2, "Real selection emits exactly one concrete handler call");
    revision := Guiyom.Widget.Tester.layout_revision_for_test(tab.all);
    root_revision := Guiyom.Widget.Tester.layout_revision_for_test(root.all);
    tab.set_selection_changed_handler(handler_b'unrestricted_access, context_b'Address);
    require(calls_a = 2 and then calls_b = 0 and then
      Interfaces."="(revision, Guiyom.Widget.Tester.layout_revision_for_test(tab.all)) and then
      Interfaces."="(root_revision, Guiyom.Widget.Tester.layout_revision_for_test(root.all)),
      "Replacement captures a new handler/context pair without layout or notification");
    expected_index := 2; detached := tab.detach_page(2); destroy_widget(detached);
    require(calls_a = 2 and then calls_b = 1,
      "Selected-page detach notifies the successor once through only the replacement");
    expected_index := 1; detached := tab.detach_page(1); destroy_widget(detached);
    require(calls_b = 1, "Ordinal-only shift preserves selected page identity without notification");
    expected_index := 0; detached := tab.detach_page(1); destroy_widget(detached);
    require(calls_b = 2 and then tab.get_page_count = 0,
      "Final selected-page detach notifies the committed empty state exactly once");
    revision := Guiyom.Widget.Tester.layout_revision_for_test(tab.all);
    root_revision := Guiyom.Widget.Tester.layout_revision_for_test(root.all);
    tab.set_selection_changed_handler(null);
    tab.set_selection_changed_handler(null);
    require(Interfaces."="(revision, Guiyom.Widget.Tester.layout_revision_for_test(tab.all)) and then
      Interfaces."="(root_revision, Guiyom.Widget.Tester.layout_revision_for_test(root.all)),
      "Clearing a borrowed handler is passive and idempotent");
    tab.add_page("After clear", new_page);
    require(calls_a = 2 and then calls_b = 2 and then locked_calls = 0 and then
      Guiyom.Widget.Tester.active_reference_count_for_test(tab.all) = refs,
      "Cleared registration receives no later event and all callbacks release exact holds off-root");
    destroy_widget(root); tab := null;
  exception when others =>
    destroy_widget(detached); destroy_widget(root); tab := null; raise;
  end test_concrete_selection_handler;

  procedure test_selection_handler_reentry_and_lifetime
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type System.Address;
    type Action_Kind is (Quiet, Reenter, Clear, Replace, Raise_Error, Destroy_Root);
    action : Action_Kind := Quiet;
    root : Guiyom.Widget.Widget_Access := null;
    tab : Guiyom.Widget.Tab_View.Tab_View_Access := null;
    held : Guiyom.Widget.Widget_Access := null;
    derived : Handler_Chain_Tab_Access := null;
    context_a, context_b : aliased constant Natural := 0;
    calls_a, calls_b, locked_calls : Natural := 0;
    completed, raised : Boolean := False;
    before_holds, retired_refusals : Natural;
    procedure require (condition : Boolean; message : String) is
    begin
      Clair.Test.Assertions.assert_true(reporter, condition, message);
      if not condition then raise Program_Error with message; end if;
    end require;
    procedure handler_b
      (sender : access Guiyom.Widget.Tab_View.Object'class; user_data : System.Address) is
    begin
      calls_b := calls_b + 1;
      require(user_data = context_b'Address and then sender.get_selected_index = 1,
        "Nested replacement receives its own context and committed nested selection");
      if Guiyom.Widget.Tester.boundary_owned_by_current_task_for_test(root.all) then
        locked_calls := locked_calls + 1;
      end if;
    end handler_b;
    procedure handler_a
      (sender : access Guiyom.Widget.Tab_View.Object'class; user_data : System.Address)
    is
      requested : constant Action_Kind := action;
    begin
      calls_a := calls_a + 1; action := Quiet;
      require(user_data = context_a'Address and then
        Guiyom.Widget.Widget_Access(sender) = Guiyom.Widget.Widget_Access(tab),
        "Reentrant handler retains exact sender and borrowed context identity");
      if Guiyom.Widget.Tester.boundary_owned_by_current_task_for_test(root.all) then
        locked_calls := locked_calls + 1;
      end if;
      case requested is
        when Quiet => null;
        when Reenter => sender.set_selected_index(1);
        when Clear =>
          sender.set_selection_changed_handler(null); sender.set_selected_index(1);
        when Replace =>
          sender.set_selection_changed_handler(handler_b'unrestricted_access, context_b'Address);
          sender.set_selected_index(1);
        when Raise_Error => raise Constraint_Error with "C2o selection callback failure";
        when Destroy_Root =>
          -- No borrowed pointer is dereferenced afterward; the external hold
          -- permits only retirement refusal checks and terminal release.
          tab := null; destroy_widget(root);
      end case;
      completed := True;
    end handler_a;
  begin
    for requested in Reenter .. Destroy_Root loop
      calls_a := 0; calls_b := 0; locked_calls := 0; completed := False; raised := False;
      root := Guiyom.Widget.Tester.create_root_endpoint_probe;
      tab := Guiyom.Widget.Tab_View.create;
      root.add_child(Guiyom.Widget.Widget_Access(tab));
      tab.add_page("One", new_page); tab.add_page("Two", new_page);
      tab.set_selection_changed_handler(handler_a'unrestricted_access, context_a'Address);
      before_holds := Guiyom.Widget.Tester.active_reference_count_for_test(tab.all);
      if requested = Destroy_Root then
        held := Guiyom.Widget.Widget_Access(tab);
        require(Guiyom.Widget.retain_live(held), "Independent test hold spans genuine callback root destruction");
      end if;
      action := requested;
      begin
        tab.set_selected_index(2);
      exception when error : Constraint_Error =>
        if requested /= Raise_Error or else
          Ada.Exceptions.Exception_Message(error) /= "C2o selection callback failure"
        then raise; end if;
        raised := True;
      end;
      if requested = Destroy_Root then
        require(root = null and then tab = null and then calls_a = 1 and then completed,
          "Concrete handler may destroy the receiver root without a late borrowed dereference");
        retired_refusals := 0;
        -- Storage remains retained but lifecycle is no longer Alive. Neither
        -- registration nor an explicit base-hook call may invoke user code.
        begin
          Guiyom.Widget.Tab_View.Object(held.all).set_selection_changed_handler(null);
        exception when error : Program_Error =>
          if Ada.Exceptions.Exception_Message(error) /=
            "Guiyom.Tab_View: operation requires an Alive Tab_View" then raise; end if;
          retired_refusals := retired_refusals + 1;
        end;
        begin
          Guiyom.Widget.Tab_View.on_selection_changed(Guiyom.Widget.Tab_View.Object(held.all));
        exception when error : Program_Error =>
          if Ada.Exceptions.Exception_Message(error) /=
            "Guiyom.Tab_View: operation requires an Alive Tab_View" then raise; end if;
          retired_refusals := retired_refusals + 1;
        end;
        require(retired_refusals = 2 and then calls_a = 1,
          "Retained retired receiver rejects setter and default hook before any callback");
        Guiyom.Widget.release_live(held); held := null;
      else
        require(Guiyom.Widget.Tester.active_reference_count_for_test(tab.all) = before_holds,
          "Normal, reentrant and raising callback returns restore exact notification holds");
        case requested is
          when Reenter => require(calls_a = 2 and then tab.get_selected_index = 1 and then completed,
            "Reentrant semantic selection invokes one callback per committed transition");
          when Clear => require(calls_a = 1 and then calls_b = 0 and then
            tab.get_selected_index = 1 and then completed,
            "Self-clear suppresses the nested event without draining the active callback");
          when Replace => require(calls_a = 1 and then calls_b = 1 and then
            tab.get_selected_index = 1 and then completed,
            "Self-replacement affects the nested event while the captured original callback finishes");
          when Raise_Error =>
            require(raised and then not completed and then calls_a = 1 and then tab.get_selected_index = 2,
              "Raising callback preserves committed state and propagates its original exception");
            tab.set_selected_index(1);
            require(calls_a = 2 and then completed, "A later distinct event remains usable after callback exception");
          when others => null;
        end case;
        destroy_widget(root); tab := null;
      end if;
      require(locked_calls = 0, "All concrete callback variants execute outside original-root LCBS");
    end loop;

    root := Guiyom.Widget.Tester.create_root_endpoint_probe;
    derived := new Handler_Chain_Tab; tab := Guiyom.Widget.Tab_View.Tab_View_Access(derived);
    root.add_child(Guiyom.Widget.Widget_Access(tab));
    tab.add_page("One", new_page); tab.add_page("Two", new_page);
    calls_a := 0; action := Quiet;
    tab.set_selection_changed_handler(handler_a'unrestricted_access, context_a'Address);
    tab.set_selected_index(2);
    require(derived.changes = 2 and then calls_a = 0,
      "Existing virtual override remains sole dispatch and does not automatically double-call registration");
    derived.chain_default := True; tab.set_selected_index(1);
    require(derived.changes = 3 and then calls_a = 1 and then locked_calls = 0,
      "Explicit base-hook chaining opts a derived override into the registered callback once");
    destroy_widget(root); tab := null; derived := null;
  exception when others =>
    destroy_widget(root); tab := null; derived := null;
    if held /= null then Guiyom.Widget.release_live(held); held := null; end if;
    raise;
  end test_selection_handler_reentry_and_lifetime;

  procedure test_pure_layout_scalars
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Probe renames Guiyom.Widget.Tab_View.Tester;
    use type Guiyom.Size;
    use type Guiyom.Measure_Constraints;
    type Header_Case is record
      text_width, text_height : Guiyom.Coord;
      pad_x, pad_y, minimum : Guiyom.Extent;
      expected : Guiyom.Size;
    end record;
    headers : constant array (Positive range <>) of Header_Case :=
      [(0, 0, 0, 0, 32, (32, 32)),
       (0, 0, 3, 5, 0, (6, 10)),
       (17, 9, 4, 3, 32, (32, 32)),
       (100, 40, 12, 8, 32, (124, 56)),
       (Guiyom.Coord'Last, Guiyom.Coord'Last, 1, 1, 0,
        (Guiyom.Extent'Last, Guiyom.Extent'Last)),
       (0, 0, Guiyom.Extent'Last, Guiyom.Extent'Last / 2 + 1, 0,
        (Guiyom.Extent'Last, Guiyom.Extent'Last)),
       (1, 1, 0, 0, Guiyom.Extent'Last,
        (Guiyom.Extent'Last, Guiyom.Extent'Last))];
    finite_heights : constant array (Positive range <>) of Guiyom.Extent :=
      [0, 31, 32, 33, Guiyom.Extent'Last];
    input, expected : Guiyom.Measure_Constraints;
    result : Guiyom.Measure_Result;
    type Allocation_Case is record
      allocation : Guiyom.Rect;
      header : Guiyom.Extent;
      expected : Guiyom.Rect;
    end record;
    allocations : constant array (Positive range <>) of Allocation_Case :=
      [((7, 9, 0, 0), 32, (0, 0, 0, 0)),
       ((7, 9, 8, 3), 32, (0, 3, 8, 0)),
       ((-7, -9, 8, 100), 32, (0, 32, 8, 68)),
       ((0, 0, Guiyom.Coord'First, 100), 32,
        (0, 32, Guiyom.Coord'First, 68)),
       ((Guiyom.Coord'Last, Guiyom.Coord'First, Guiyom.Coord'Last, Guiyom.Coord'Last),
        Guiyom.Extent'Last, (0, Guiyom.Coord'Last, Guiyom.Coord'Last, 0)),
       ((0, 0, Guiyom.Coord'Last, Guiyom.Coord'Last), 32,
        (0, 32, Guiyom.Coord'Last, Guiyom.Coord'Last - 32))];
  begin
    for item of headers loop
      Clair.Test.Assertions.assert_true(reporter,
        Probe.header_size_for_test((item.text_width, item.text_height),
          item.pad_x, item.pad_y, item.minimum) = item.expected,
        "Pure header scalar preserves zero, minimum and saturating padding/extents");
    end loop;
    for negative in 1 .. 4 loop
      declare
        rejected : Boolean := False;
        value : constant Guiyom.Coord :=
          (if negative <= 2 then -1 else Guiyom.Coord'First);
      begin
        begin
          declare
            result_size : constant Guiyom.Size := Probe.header_size_for_test
              ((width => (if negative mod 2 = 1 then value else 0),
                height => (if negative mod 2 = 0 then value else 0)), 3, 5, 0);
          begin
            Clair.Test.Assertions.assert_true(reporter, False,
              "Negative text extent unexpectedly returned width" & result_size.width'Image);
          end;
        exception when error : Constraint_Error =>
          if Ada.Exceptions.Exception_Message(error) /=
            "Guiyom.Widget: negative measured extent" then raise; end if;
          rejected := True;
        end;
        Clair.Test.Assertions.assert_true(reporter, rejected,
          "Negative width or height is rejected by the unchanged Legacy extent conversion");
      end;
    end loop;
    for extreme in Boolean loop
      declare
        rejected : Boolean := False;
      begin
        begin
          declare
            result_rect : constant Guiyom.Rect := Probe.selected_page_allocation_for_test
              ((0, 0, 8, (if extreme then Guiyom.Coord'First else -1)), 32);
          begin
            Clair.Test.Assertions.assert_true(reporter, False,
              "Negative allocation height unexpectedly returned" & result_rect.height'Image);
          end;
        exception when error : Constraint_Error =>
          if Ada.Exceptions.Exception_Message(error) /=
            "Guiyom.Widget: negative measured extent" then raise; end if;
          rejected := True;
        end;
        Clair.Test.Assertions.assert_true(reporter, rejected,
          "Negative allocation height is rejected rather than silently clamped");
      end;
    end loop;
    for height of finite_heights loop
      input := (horizontal => (100, Guiyom.finite_limit(200)),
        vertical => (0, Guiyom.finite_limit(height)));
      expected := (horizontal => (0, Guiyom.finite_limit(200)),
        vertical => (0, Guiyom.finite_limit((if height <= 32 then 0 else height - 32))));
      Clair.Test.Assertions.assert_true(reporter,
        Probe.selected_page_constraints_for_test(input, 32) = expected,
        "Selected page receives original maximum minus header with both minima loosened");
    end loop;
    input := (horizontal => (100, Guiyom.unbounded_limit),
      vertical => (200, Guiyom.unbounded_limit));
    expected := (horizontal => (0, Guiyom.unbounded_limit), vertical => (0, Guiyom.unbounded_limit));
    Clair.Test.Assertions.assert_true(reporter,
      Probe.selected_page_constraints_for_test(input, Guiyom.Extent'Last) = expected,
      "An extreme header never converts unbounded original constraints into finite ones");
    input := (horizontal => (10, Guiyom.finite_limit(200)),
      vertical => (80, Guiyom.finite_limit(160)));
    expected := (horizontal => (0, Guiyom.finite_limit(200)), vertical => (0, Guiyom.finite_limit(128)));
    Clair.Test.Assertions.assert_true(reporter,
      Probe.selected_page_constraints_for_test(input, 32) = expected,
      "Original nonzero vertical minimum is loosened rather than reduced into the child");
    result := Probe.compose_measurement_for_test(32, 40,
      (minimum => (10, 8), preferred => (50, 30)));
    Clair.Test.Assertions.assert_true(reporter,
      result = (minimum => (32, 48), preferred => (50, 70)),
      "Raw Tab composition uses selected header width and selected page components independently");
    result := Probe.compose_measurement_for_test(Guiyom.Extent'Last, Guiyom.Extent'Last - 3,
      (minimum => (1, 4), preferred => (Guiyom.Extent'Last, Guiyom.Extent'Last)));
    Clair.Test.Assertions.assert_true(reporter,
      result = (minimum => (Guiyom.Extent'Last, Guiyom.Extent'Last),
                preferred => (Guiyom.Extent'Last, Guiyom.Extent'Last)),
      "Both raw height components saturate without overflow at the actual Extent bound");
    result := Probe.compose_measurement_for_test(0, 0,
      (minimum => (0, 0), preferred => (0, 0)));
    Clair.Test.Assertions.assert_true(reporter,
      result = (minimum => (0, 0), preferred => (0, 0)), "Zero scalar composition remains exactly zero");
    for item of allocations loop
      Clair.Test.Assertions.assert_true(reporter,
        Probe.selected_page_allocation_for_test(item.allocation, item.header) = item.expected,
        "Raw page rectangle bounds the header within valid height and preserves signed width exactly");
    end loop;
  end test_pure_layout_scalars;

  type Constraint_Page is new Guiyom.Widget.Object with record
    measures, arrangements : Natural := 0;
    last_constraints : Guiyom.Measure_Constraints :=
      (horizontal => (0, Guiyom.unbounded_limit), vertical => (0, Guiyom.unbounded_limit));
  end record;
  type Constraint_Page_Access is access all Constraint_Page;
  overriding function on_measure
    (self : in out Constraint_Page; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result;
  overriding procedure on_arrange
    (self : in out Constraint_Page; allocated_rect : Guiyom.Rect);
  overriding function on_measure
    (self : in out Constraint_Page; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result is
  begin
    self.measures := self.measures + 1; self.last_constraints := constraints;
    return (minimum => (10, 8), preferred => (50, 30));
  end on_measure;
  overriding procedure on_arrange
    (self : in out Constraint_Page; allocated_rect : Guiyom.Rect) is
    pragma Unreferenced(allocated_rect);
  begin
    self.arrangements := self.arrangements + 1;
  end on_arrange;

  procedure test_legacy_scalar_handoff
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Measure_Constraints;
    root : Guiyom.Widget.Widget_Access := Guiyom.Widget.Tester.create_root_endpoint_probe
      (scales => (display_scale => Guiyom.UNIT_SCALE, text_scale_factor => Guiyom.UNIT_SCALE,
        font_scale => Guiyom.UNIT_SCALE));
    tab : Guiyom.Widget.Tab_View.Tab_View_Access := Guiyom.Widget.Tab_View.create;
    first, second, third : Constraint_Page_Access;
    first_geometry : Guiyom.Rect;
    limits : Guiyom.Measure_Constraints :=
      (horizontal => (0, Guiyom.finite_limit(200)), vertical => (0, Guiyom.finite_limit(160)));
    expected_child : constant Guiyom.Measure_Constraints :=
      (horizontal => (0, Guiyom.finite_limit(200)), vertical => (0, Guiyom.finite_limit(128)));
  begin
    root.add_child(Guiyom.Widget.Widget_Access(tab));
    tab.measure(limits); tab.arrange((0, 0, 0, 0));
    Clair.Test.Assertions.assert_true(reporter,
      tab.get_measure_result = (minimum => (0, 0), preferred => (0, 0)) and then
      tab.get_page_count = 0 and then tab.get_selected_index = 0,
      "Empty Legacy Tab keeps zero raw/public measurement and no selected allocation");
    first := new Constraint_Page; second := new Constraint_Page; third := new Constraint_Page;
    tab.add_page("One", Guiyom.Widget.Widget_Access(first));
    tab.add_page("A much longer inactive title", Guiyom.Widget.Widget_Access(second));
    tab.add_page("Third", Guiyom.Widget.Widget_Access(third));
    tab.measure(limits); tab.arrange((7, 9, 200, 160));
    Clair.Test.Assertions.assert_true(reporter,
      tab.get_text_layout_factory = null and then first.last_constraints = expected_child and then
      tab.get_measure_result = (minimum => (32, 40), preferred => (50, 62)) and then
      first.get_geometry = (0, 32, 200, 128) and then
      first.measures = 1 and then first.arrangements = 1 and then
      second.measures = 0 and then second.arrangements = 0 and then third.measures = 0,
      "Factory-free Legacy uses minimum-only headers, original child envelope and selected-only composition");
    limits.horizontal.minimum := 100; limits.vertical.minimum := 80;
    tab.measure(limits);
    Clair.Test.Assertions.assert_true(reporter, first.last_constraints = expected_child,
      "Legacy selected-page handoff loosens both original minima without substituting allocation width");
    first_geometry := first.get_geometry;
    tab.set_selected_index(2); tab.measure(limits); tab.arrange((5, 6, 8, 3));
    Clair.Test.Assertions.assert_true(reporter,
      second.last_constraints = expected_child and then second.get_geometry = (0, 3, 8, 0) and then
      first.get_geometry = first_geometry and then first.measures = 2 and then first.arrangements = 1 and then
      second.measures = 1 and then second.arrangements = 1 and then
      third.measures = 0 and then third.arrangements = 0,
      "Narrow final allocation does not remeasure hidden pages or rewrite original selected constraints");
    tab.arrange((0, 0, 0, 0));
    Clair.Test.Assertions.assert_true(reporter,
      second.get_geometry = (0, 0, 0, 0) and then second.measures = 1 and then
      second.arrangements = 2 and then first.get_geometry = first_geometry,
      "Zero allocation saturates remaining page height without measuring hidden pages");
    destroy_widget(root); tab := null;
  exception when others =>
    destroy_widget(root); tab := null; raise;
  end test_legacy_scalar_handoff;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Tab pure layout scalar boundaries", test_pure_layout_scalars'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Tab Legacy original-constraint scalar handoff", test_legacy_scalar_handoff'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Tab concrete selection handler and passive registration",
       test_concrete_selection_handler'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Tab selection handler reentry and lifetime",
       test_selection_handler_reentry_and_lifetime'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Tab unchanged endpoints reveal scrolled header and ring",
       test_endpoint_reveals_scrolled_selection'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Tab structural repair preserves indication",
       test_structural_focus_preserves_indicator'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Tab keyboard callbacks retain newer focus authority",
       test_keyboard_selection_focus_reentry'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tab View state, selection, and titles",
       test_state_selection_and_titles'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tab View structural admission and detach",
       test_structural_admission_and_detach'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tab View selection callback reentry",
       test_selection_callback_reentry'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tab View header layout failure retains exact ownership",
       test_header_layout_failure_retains_owner'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tab View selected-page layout and header resources",
       test_layout_render_and_resource_bounds'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tab View Theme roles and logical scale",
       test_theme_and_logical_scale'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tab View pointer keyboard and header states",
       test_interaction_keyboard_and_header_states'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tab View focus repair and unrelated focus",
       test_focus_repair_and_unrelated_focus'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tab View focus reentry keeps selection coherent",
       test_focus_reentry_keeps_selection_coherent'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tab View large overflow reveal wheel and clamp",
       test_large_overflow_reveal_wheel_and_clamp'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tab View repeated lifecycle",
       test_repeated_lifecycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tab View attached Label quarantine preserves page ownership",
       test_attached_label_quarantine_preserves_pages'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tab View header cleanup quarantine preserves page ownership",
       test_header_cleanup_quarantine_preserves_pages'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tab View retirement preparation preserves page state",
       test_retirement_prepare_preserves_page_state'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tab View target failure preserves page metadata",
       test_boundary_failure_preserves_page_metadata'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Concrete container detach metadata commits consistently",
       test_container_detach_metadata_commit'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tab View late attachment rollback preserves page metadata",
       test_attach_rollback_preserves_page_metadata'access);
  end run;

end Tests.Tab_View;

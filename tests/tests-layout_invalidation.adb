-- ============================================================================
-- tests-layout_invalidation.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom;
with Guiyom.Session;
with Guiyom.Session.Runtime_Fixture;
with Guiyom.Widget;
with Guiyom.Widget.Expander;
with Guiyom.Widget.Label;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.Text_Field;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;

package body Tests.Layout_Invalidation is


  type Test_Fixture is limited record
    session             : aliased Guiyom.Session.Context;
    win                 : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    row                 : Guiyom.Widget.Layout.Row.Row_Access := null;
    label               : Guiyom.Widget.Label.Label_Access := null;
    text_field          : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    expander            : Guiyom.Widget.Expander.Expander_Access := null;
    expander_content    : Guiyom.Widget.Label.Label_Access := null;
    session_initialized : Boolean := False;
  end record;

  procedure finalize (fixture : in out Test_Fixture);

  procedure clear_pending_work (fixture : in out Test_Fixture) is
  begin
    Guiyom.Widget.Window.Tester.clear_pending_work_for_test (fixture.win);
  end clear_pending_work;

  procedure initialize (fixture : in out Test_Fixture) is
  begin
    Guiyom.Session.Runtime_Fixture.initialize (fixture.session);
    fixture.session_initialized := True;

    fixture.win := Guiyom.Widget.Window.create
                     (context             => fixture.session'unchecked_access,
                      initial_client_size =>
                        (width  => Guiyom.Extent(640),
                         height => Guiyom.Extent(480)),
                      title               => "Layout invalidation test");

    fixture.row := Guiyom.Widget.Layout.Row.create;
    fixture.win.add_child (Guiyom.Widget.Widget_Access(fixture.row));

    fixture.label := Guiyom.Widget.Label.create ("Initial label");
    fixture.row.add_child (Guiyom.Widget.Widget_Access(fixture.label));

    fixture.text_field :=
      Guiyom.Widget.Text_Field.create ("Initial text");
    fixture.row.add_child (Guiyom.Widget.Widget_Access(fixture.text_field));
    fixture.text_field.set_placeholder_text ("Initial hint");

    fixture.expander := Guiyom.Widget.Expander.create ("Initial title");
    fixture.row.add_child (Guiyom.Widget.Widget_Access(fixture.expander));

    fixture.expander_content := Guiyom.Widget.Label.create ("Content");
    fixture.expander.set_content
      (Guiyom.Widget.Widget_Access(fixture.expander_content));

    clear_pending_work (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end initialize;

  procedure finalize (fixture : in out Test_Fixture) is
  begin
    if not fixture.win.is_null then
      Guiyom.Widget.Window.destroy (fixture.win);
    end if;

    if fixture.session_initialized then
      Guiyom.Session.Runtime_Fixture.finalize (fixture.session);
      fixture.session_initialized := False;
    end if;
  end finalize;

  procedure assert_layout_work
    (fixture  : in out Test_Fixture;
     reporter : in out Clair.Test.Reporter.Context;
     message  : String)
  is
    layout_pending : constant Boolean :=
      Guiyom.Widget.Window.Tester.is_layout_pending (fixture.win);
    paint_pending  : constant Boolean :=
      Guiyom.Widget.Window.Tester.is_paint_pending (fixture.win);
  begin
    Clair.Test.Assertions.assert_true
      (reporter, layout_pending and then paint_pending, message);
  end assert_layout_work;

  procedure assert_no_pending_work
    (fixture  : in out Test_Fixture;
     reporter : in out Clair.Test.Reporter.Context;
     message  : String)
  is
    layout_pending : constant Boolean :=
      Guiyom.Widget.Window.Tester.is_layout_pending (fixture.win);
    paint_pending  : constant Boolean :=
      Guiyom.Widget.Window.Tester.is_paint_pending (fixture.win);
  begin
    Clair.Test.Assertions.assert_true
      (reporter, not layout_pending and then not paint_pending, message);
  end assert_no_pending_work;

  procedure test_changed_layout_setters_invalidate
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
  begin
    initialize (fixture);

    fixture.label.set_text ("Changed label");
    assert_layout_work
      (fixture, reporter, "Changed Label text must invalidate layout.");

    clear_pending_work (fixture);
    fixture.text_field.set_text ("Changed text");
    assert_layout_work
      (fixture, reporter, "Changed Text_Field text must invalidate layout.");

    clear_pending_work (fixture);
    fixture.text_field.set_placeholder_text ("Changed hint");
    assert_layout_work
      (fixture, reporter, "Changed placeholder text must invalidate layout.");

    clear_pending_work (fixture);
    fixture.row.set_spacing (7);
    assert_layout_work
      (fixture, reporter, "Changed Box spacing must invalidate layout.");

    clear_pending_work (fixture);
    fixture.row.set_child_grow_weight
      (Guiyom.Widget.Widget_Access(fixture.label), 1);
    assert_layout_work
      (fixture, reporter, "Changed child grow must invalidate layout.");

    clear_pending_work (fixture);
    fixture.row.set_child_grow_weight
      (Guiyom.Widget.Widget_Access(fixture.label), 0);
    assert_layout_work
      (fixture, reporter, "Restored child grow must invalidate layout.");

    clear_pending_work (fixture);
    fixture.label.set_size_policy (Guiyom.preferred_size (120, 30));
    assert_layout_work
      (fixture, reporter, "Changed size policy must invalidate layout.");

    clear_pending_work (fixture);
    fixture.label.clear_size_policy;
    assert_layout_work
      (fixture, reporter, "Clearing a changed size policy must invalidate " &
                          "layout.");

    clear_pending_work (fixture);
    fixture.label.set_visible (False);
    assert_layout_work
      (fixture, reporter, "Changed visibility must invalidate layout.");

    clear_pending_work (fixture);
    fixture.expander.set_title ("Changed title");
    assert_layout_work
      (fixture, reporter, "Changed Expander title must invalidate layout.");

    clear_pending_work (fixture);
    fixture.expander.set_expanded (True);
    assert_layout_work
      (fixture, reporter, "Changed Expander state must invalidate layout.");

    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_changed_layout_setters_invalidate;

  procedure test_same_value_layout_setters_are_no_ops
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
  begin
    initialize (fixture);

    fixture.label.set_text ("Initial label");
    assert_no_pending_work
      (fixture, reporter, "Same Label text must schedule no work.");

    clear_pending_work (fixture);
    fixture.text_field.set_text ("Initial text");
    assert_no_pending_work
      (fixture, reporter, "Same Text_Field text must schedule no work.");

    clear_pending_work (fixture);
    fixture.text_field.set_placeholder_text ("Initial hint");
    assert_no_pending_work
      (fixture, reporter, "Same placeholder text must schedule no work.");

    clear_pending_work (fixture);
    fixture.row.set_spacing (0);
    assert_no_pending_work
      (fixture, reporter, "Same Box spacing must schedule no work.");

    clear_pending_work (fixture);
    fixture.row.set_child_grow_weight
      (Guiyom.Widget.Widget_Access(fixture.label), 0);
    assert_no_pending_work
      (fixture, reporter, "Default child grow must schedule no work.");

    fixture.row.set_child_grow_weight
      (Guiyom.Widget.Widget_Access(fixture.label), 3);
    clear_pending_work (fixture);
    fixture.row.set_child_grow_weight
      (Guiyom.Widget.Widget_Access(fixture.label), 3);
    assert_no_pending_work
      (fixture, reporter, "The same child grow must schedule no work.");

    fixture.row.set_child_grow_weight
      (Guiyom.Widget.Widget_Access(fixture.label), 0);
    clear_pending_work (fixture);
    fixture.label.clear_size_policy;
    assert_no_pending_work
      (fixture, reporter, "Clearing the default size policy must schedule no " &
                          "work.");

    fixture.label.set_size_policy (Guiyom.preferred_size (120, 30));
    clear_pending_work (fixture);
    fixture.label.set_size_policy (Guiyom.preferred_size (120, 30));
    assert_no_pending_work
      (fixture, reporter, "The same size policy must schedule no work.");

    fixture.label.clear_size_policy;
    clear_pending_work (fixture);
    fixture.label.clear_size_policy;
    assert_no_pending_work
      (fixture, reporter, "Repeated size policy clear must schedule no work.");

    clear_pending_work (fixture);
    fixture.label.set_visible (True);
    assert_no_pending_work
      (fixture, reporter, "Same visibility must schedule no work.");

    clear_pending_work (fixture);
    fixture.expander.set_title ("Initial title");
    assert_no_pending_work
      (fixture, reporter, "Same Expander title must schedule no work.");

    clear_pending_work (fixture);
    fixture.expander.set_content
      (Guiyom.Widget.Widget_Access(fixture.expander_content));
    assert_no_pending_work
      (fixture, reporter, "Same Expander content must schedule no work.");

    clear_pending_work (fixture);
    fixture.expander.set_expanded (False);
    assert_no_pending_work
      (fixture, reporter, "Same Expander state must schedule no work.");

    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_same_value_layout_setters_are_no_ops;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Changed layout setters invalidate the root",
       test_changed_layout_setters_invalidate'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Same-value layout setters schedule no work",
       test_same_value_layout_setters_are_no_ops'access);
  end run;

end Tests.Layout_Invalidation;

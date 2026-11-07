-- ============================================================================
-- tests-widget_hierarchy.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Widget;
with Guiyom.Events;
with Guiyom.Widget.Split_Pane;
with Guiyom.Widget.Focus;
with Guiyom.Widget.Tester;
with Clair.Test.Assertions;
with System;

package body Tests.Widget_Hierarchy is

  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Events.Mouse_Button_Kind;

  type Test_Widget is new Guiyom.Widget.Object with null record;

  type Pointer_Probe is new Guiyom.Widget.Object with record
    armed : Boolean := False;
    cancellations : Natural := 0;
    drag_motions : Natural := 0;
    observed_releases : Natural := 0;
    late_cancellations : Natural := 0;
    fail_press : Boolean := False;
    fail_release : Boolean := False;
    fail_retirement : Boolean := False;
    repress_on_release : Boolean := False;
    repress_parent : Guiyom.Widget.Widget_Access := null;
    release_commits : Natural := 0;
    motion_during_release : Boolean := False;
    saved_context : Guiyom.Widget.Pointer_Context;
  end record;

  overriding procedure on_input_retired_locked
    (self : in out Pointer_Probe; scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean);

  overriding procedure on_button_press
    (self : in out Pointer_Probe; ev : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);
  overriding procedure on_button_release
    (self : in out Pointer_Probe; ev : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);
  overriding procedure on_mouse_motion
    (self : in out Pointer_Probe; ev : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);
  overriding procedure on_input_reset
    (self : in out Pointer_Probe; ev : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_input_retired_locked
    (self : in out Pointer_Probe; scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean) is
    use type Guiyom.Widget.Input_Retirement_Scope;
  begin
    if scope /= Guiyom.Widget.Keyboard_Input then
      repaint_needed := repaint_needed or self.armed;
      self.armed := False;
      if self.fail_retirement then
        raise Program_Error with "pointer retirement fixture";
      end if;
    end if;
  end on_input_retired_locked;

  overriding procedure on_button_press
    (self : in out Pointer_Probe; ev : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context) is
    token : Guiyom.Widget.Lock_Token;
    current : Boolean;
  begin
    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, current);
    if not current then return; end if;
    self.saved_context := pointer_context;
    if ev.button.which = Guiyom.Events.Left then self.armed := True; end if;
    Guiyom.Widget.release (token);
    if self.fail_press then raise Program_Error with "pointer press fixture"; end if;
  end on_button_press;

  overriding procedure on_button_release
    (self : in out Pointer_Probe; ev : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context) is
    token : Guiyom.Widget.Lock_Token;
    current : Boolean;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>), others => <>);
    motion : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion, motion => (x => 2, y => 2), others => <>);
  begin
    if self.motion_during_release then
      self.motion_during_release := False;
      self.on_mouse_motion (motion'access);
    end if;
    if self.repress_parent /= null then
      declare
        parent : constant Guiyom.Widget.Widget_Access := self.repress_parent;
      begin
        self.repress_parent := null;
        press.button.x := 11;
        parent.on_button_press (press'access);
      end;
    end if;
    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, current);
    if not current then return; end if;
    self.release_commits := self.release_commits + 1;
    if ev.button.which = Guiyom.Events.Left then self.armed := False; end if;
    Guiyom.Widget.release (token);
    if self.repress_on_release then
      self.repress_on_release := False;
      self.on_button_press (press'access);
    end if;
    if self.fail_release then raise Program_Error with "pointer release fixture"; end if;
  end on_button_release;

  overriding procedure on_mouse_motion
    (self : in out Pointer_Probe; ev : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context) is
    pragma Unreferenced (ev);
    token : Guiyom.Widget.Lock_Token;
    current : Boolean;
  begin
    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, current);
    if not current then return; end if;
    if self.armed then self.drag_motions := self.drag_motions + 1; end if;
    Guiyom.Widget.release (token);
  end on_mouse_motion;

  overriding procedure on_input_reset
    (self : in out Pointer_Probe; ev : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context) is
    token : Guiyom.Widget.Lock_Token;
    current : Boolean;
  begin
    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, current);
    if not current then return; end if;
    if ev.kind in Guiyom.Events.Mouse_Cancel | Guiyom.Events.Input_Reset then
      self.cancellations := self.cancellations + 1;
    end if;
    Guiyom.Widget.release (token);
  end on_input_reset;

  function observe_release
    (widget : access Guiyom.Widget.Object'class;
     ev : access constant Guiyom.Events.Event; user_data : System.Address)
    return Boolean
  is
    pragma Unreferenced (ev, user_data);
  begin
    Pointer_Probe(widget.all).observed_releases :=
      Pointer_Probe(widget.all).observed_releases + 1;
    return False;
  end observe_release;

  function recapture_on_cancel
    (widget : access Guiyom.Widget.Object'class;
     ev : access constant Guiyom.Events.Event; user_data : System.Address)
    return Boolean
  is
    pragma Unreferenced (ev, user_data);
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>), others => <>);
  begin
    widget.on_button_press (press'access);
    return False;
  end recapture_on_cancel;

  function observe_late_cancel
    (widget : access Guiyom.Widget.Object'class;
     ev : access constant Guiyom.Events.Event; user_data : System.Address)
    return Boolean
  is
    pragma Unreferenced (ev, user_data);
  begin
    Pointer_Probe(widget.all).late_cancellations :=
      Pointer_Probe(widget.all).late_cancellations + 1;
    return False;
  end observe_late_cancel;

  procedure test_exact_pointer_interleavings
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root, middle, other : aliased Test_Widget;
    leaf : aliased Pointer_Probe;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>), others => <>);
    release_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 1, y => 1, which => Guiyom.Events.Right, others => <>), others => <>);
    motion : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion, motion => (x => 2, y => 2), others => <>);
    cancel : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Cancel, others => <>);
    id : Guiyom.Widget.Listener_Id;
    old_context : Guiyom.Widget.Pointer_Context;
    failed : Boolean;
    baseline : Natural;
    procedure cleanup is
    begin
      root.on_input_reset (cancel'access);
      middle.on_input_reset (cancel'access);
      leaf.on_input_reset (cancel'access);
      root.remove_child (middle'unchecked_access);
      middle.remove_child (leaf'unchecked_access);
      other.remove_child (leaf'unchecked_access);
    end cleanup;
  begin
    root.add_child (middle'unchecked_access);
    middle.add_child (leaf'unchecked_access);
    middle.arrange ((0, 0, 20, 20));
    leaf.arrange ((0, 0, 20, 20));
    baseline := Guiyom.Widget.Tester.active_reference_count_for_test (leaf);
    id := leaf.add_listener (Guiyom.Events.Mouse_Button_Release, observe_release'access);
    root.on_button_press (press'access);
    root.on_button_release (release_event'access);
    Clair.Test.Assertions.assert_true (reporter,
      leaf.armed and then leaf.observed_releases = 1,
      "An unmatched release must reach a nested observer without disarming its exact capture.");
    root.on_mouse_motion (motion'access);
    Clair.Test.Assertions.assert_equal_natural (reporter, leaf.drag_motions, 1,
      "Unmatched release must preserve held motion routing.");
    release_event.button.which := Guiyom.Events.Left;
    leaf.motion_during_release := True;
    root.on_button_release (release_event'access);
    Clair.Test.Assertions.assert_equal_natural (reporter, leaf.drag_motions, 1,
      "Closing must not admit a held-motion default through passive observation.");
    Clair.Test.Assertions.assert_true (reporter, not leaf.armed,
      "Only the initiating release may close the nested capture.");
    Clair.Test.Assertions.assert_equal_natural (reporter,
      Guiyom.Widget.Tester.active_reference_count_for_test (leaf), baseline,
      "Successful exact release must settle the captured leaf hold once.");
    leaf.remove_listener (Guiyom.Events.Mouse_Button_Release, id);

    root.on_button_press (press'access);
    old_context := leaf.saved_context;
    root.set_enabled (False);
    root.set_enabled (True);
    root.on_button_press (press'access);
    leaf.on_mouse_motion (motion'access, old_context);
    Clair.Test.Assertions.assert_equal_natural (reporter, leaf.drag_motions, 1,
      "A pre-disable motion context must not mutate a replacement gesture.");
    root.on_input_reset (cancel'access);
    leaf.on_button_press (press'access);
    old_context := leaf.saved_context;
    other.add_child (leaf'unchecked_access);
    leaf.on_button_press (press'access);
    leaf.on_mouse_motion (motion'access, old_context);
    Clair.Test.Assertions.assert_equal_natural (reporter, leaf.drag_motions, 1,
      "Reparenting must revoke already-reserved descendant gesture authority.");
    leaf.on_input_reset (cancel'access);
    middle.add_child (leaf'unchecked_access);
    leaf.arrange ((0, 0, 20, 20));

    leaf.fail_press := True;
    failed := False;
    begin root.on_button_press (press'access);
    exception when Program_Error => failed := True; end;
    leaf.fail_press := False;
    Clair.Test.Assertions.assert_true (reporter, failed and then not leaf.armed and then
      not Guiyom.Widget.Tester.has_captured_widget_for_test (root),
      "Failed press must retire its exact published chain and preserve the primary failure.");
    root.on_button_press (press'access);
    leaf.fail_release := True;
    failed := False;
    begin root.on_button_release (release_event'access);
    exception when Program_Error => failed := True; end;
    leaf.fail_release := False;
    Clair.Test.Assertions.assert_true (reporter, failed and then not leaf.armed and then
      not Guiyom.Widget.Tester.has_captured_widget_for_test (root),
      "Failed release must cancel undelivered exact descendants and settle their retained links.");

    leaf.on_button_press (press'access);
    leaf.repress_on_release := True;
    leaf.on_button_release (release_event'access);
    Clair.Test.Assertions.assert_true (reporter, leaf.armed,
      "Completing an old release must preserve a callback-created replacement press.");
    leaf.on_input_reset (cancel'access);
    cleanup;
  exception
    when others => cleanup; raise;
  end test_exact_pointer_interleavings;

  procedure test_retirement_listener_recapture
    (reporter : in out Clair.Test.Reporter.Context)
  is
    leaf : aliased Pointer_Probe;
    first, second : Guiyom.Widget.Listener_Id;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>), others => <>);
    cancel : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Cancel, others => <>);
  begin
    leaf.on_button_press (press'access);
    first := leaf.add_listener (Guiyom.Events.Mouse_Cancel, recapture_on_cancel'access);
    second := leaf.add_listener (Guiyom.Events.Mouse_Cancel, observe_late_cancel'access);
    leaf.on_input_reset (cancel'access);
    Clair.Test.Assertions.assert_true (reporter,
      leaf.armed and then leaf.late_cancellations = 0,
      "An earlier retirement observer recapture must revoke later old cancellation callbacks.");
    leaf.remove_listener (Guiyom.Events.Mouse_Cancel, first);
    leaf.remove_listener (Guiyom.Events.Mouse_Cancel, second);
    leaf.on_input_reset (cancel'access);
  end test_retirement_listener_recapture;

  function destroy_on_reset
    (widget : access Guiyom.Widget.Object'class;
     ev : access constant Guiyom.Events.Event; user_data : System.Address)
    return Boolean
  is
    pragma Unreferenced (ev, user_data);
    victim : Guiyom.Widget.Widget_Access := widget.all'unchecked_access;
  begin
    Guiyom.Widget.destroy (victim);
    return False;
  end destroy_on_reset;

  procedure test_pointer_lifecycle_failure_ownership
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : aliased Test_Widget;
    leaf, sibling : aliased Pointer_Probe;
    failed : Boolean := False;
    finalized : aliased Natural := 0;
    victim : Guiyom.Widget.Widget_Access := null;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>), others => <>);
  begin
    root.add_child (leaf'unchecked_access);
    root.add_child (sibling'unchecked_access);
    leaf.on_button_press (press'access);
    sibling.on_button_press (press'access);
    leaf.fail_retirement := True;
    begin root.remove_child (leaf'unchecked_access);
    exception when Program_Error => failed := True; end;
    Clair.Test.Assertions.assert_true (reporter,
      failed and then leaf.get_parent = root'unchecked_access and then
      Guiyom.Widget.Tester.has_child_for_test (root, leaf'unchecked_access),
      "Fallible retirement must precede both sides of structural detach publication.");
    leaf.fail_retirement := False;
    root.set_enabled (False);
    Clair.Test.Assertions.assert_true (reporter, not sibling.armed,
      "A quarantined sibling must not prevent remaining subtree authority revocation.");
    root.remove_child (leaf'unchecked_access);
    root.remove_child (sibling'unchecked_access);
    Clair.Test.Assertions.assert_true (reporter, leaf.get_parent = null,
      "Quarantined input must still permit exact structural ownership cleanup.");

    victim := Guiyom.Widget.Tester.create_probe (finalized'unchecked_access);
    victim.add_listener (Guiyom.Events.Input_Reset, destroy_on_reset'access);
    victim.set_enabled (False);
    victim := null;
    Clair.Test.Assertions.assert_equal_natural (reporter, finalized, 1,
      "Disable must retain its owner across a reset-listener destruction and release it after the setter tail.");
  exception
    when others =>
      leaf.fail_retirement := False;
      root.remove_child (leaf'unchecked_access);
      root.remove_child (sibling'unchecked_access);
      if finalized = 0 and then victim /= null then Guiyom.Widget.destroy (victim); end if;
      raise;
  end test_pointer_lifecycle_failure_ownership;

  function disable_parent_after_release
    (widget : access Guiyom.Widget.Object'class;
     ev : access constant Guiyom.Events.Event; user_data : System.Address)
    return Boolean
  is
    pragma Unreferenced (ev, user_data);
    parent : constant Guiyom.Widget.Widget_Access := widget.get_parent;
  begin
    if parent /= null then parent.set_enabled (False); end if;
    return False;
  end disable_parent_after_release;

  procedure test_parent_disable_after_child_completion
    (reporter : in out Clair.Test.Reporter.Context)
  is
    parent : aliased Test_Widget;
    child : aliased Pointer_Probe;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>), others => <>);
    release_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>), others => <>);
  begin
    parent.add_child (child'unchecked_access);
    child.arrange ((0, 0, 10, 10));
    child.add_listener
      (Guiyom.Events.Mouse_Button_Release, disable_parent_after_release'access);
    parent.on_button_press (press'access);
    parent.on_button_release (release_event'access);
    Clair.Test.Assertions.assert_true (reporter,
      child.release_commits = 1 and then child.cancellations = 1 and then not child.armed,
      "Structural retirement during a completed child's release listener must deliver its exact owed reset once.");
    parent.remove_child (child'unchecked_access);
    Clair.Test.Assertions.assert_equal_natural (reporter,
      Guiyom.Widget.Tester.active_reference_count_for_test (child), 0,
      "Completed-child notification and Closing frame holds must both settle.");
  exception
    when others => parent.remove_child (child'unchecked_access); raise;
  end test_parent_disable_after_child_completion;

  procedure test_parent_replacement_during_child_closing
    (reporter : in out Clair.Test.Reporter.Context)
  is
    parent : aliased Test_Widget;
    first, second : aliased Pointer_Probe;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>), others => <>);
    release_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>), others => <>);
    motion : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion, motion => (x => 12, y => 1), others => <>);
    cancel : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Cancel, others => <>);
    procedure cleanup is
    begin
      parent.on_input_reset (cancel'access);
      parent.remove_child (first'unchecked_access);
      parent.remove_child (second'unchecked_access);
    end cleanup;
  begin
    parent.add_child (first'unchecked_access);
    parent.add_child (second'unchecked_access);
    first.arrange ((0, 0, 10, 10));
    second.arrange ((10, 0, 10, 10));
    parent.on_button_press (press'access);
    first.repress_parent := parent'unchecked_access;
    parent.on_button_release (release_event'access);
    Clair.Test.Assertions.assert_true (reporter,
      first.release_commits = 0 and then not first.armed and then
      first.cancellations = 1 and then second.armed,
      "A parent replacement during child Closing must still find and revoke the exact old child before its commit.");
    parent.on_mouse_motion (motion'access);
    Clair.Test.Assertions.assert_equal_natural (reporter, second.drag_motions, 1,
      "An old Closing frame must not clear the replacement parent's captured link.");
    cleanup;
    Clair.Test.Assertions.assert_equal_natural (reporter,
      Guiyom.Widget.Tester.active_reference_count_for_test (first), 0,
      "Closing frame and persistent capture holds must each settle exactly once.");
  exception
    when others => cleanup; raise;
  end test_parent_replacement_during_child_closing;

  procedure test_capture_replacement_cancels_old_gesture
    (reporter : in out Clair.Test.Reporter.Context)
  is
    parent : aliased Test_Widget;
    first, second : aliased Pointer_Probe;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>), others => <>);
    reset : aliased Guiyom.Events.Event := (kind => Guiyom.Events.Mouse_Cancel, others => <>);
    procedure cleanup is
    begin
      parent.on_input_reset(reset'Access);
      parent.remove_child(first'Unchecked_Access);
      parent.remove_child(second'Unchecked_Access);
    end cleanup;
  begin
    parent.add_child(first'Unchecked_Access);
    parent.add_child(second'Unchecked_Access);
    first.arrange((0, 0, 10, 10));
    second.arrange((10, 0, 10, 10));
    parent.on_button_press(press'Access);
    press.button.x := 11;
    parent.on_button_press(press'Access);
    Clair.Test.Assertions.assert_true
      (reporter, not first.armed and then first.cancellations = 1 and then second.armed,
       "Replacing capture must cancel the displaced gesture before routing the new press.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_capture_replacement_cancels_old_gesture;


  procedure test_nested_capture_reset_reaches_leaf
    (reporter : in out Clair.Test.Reporter.Context)
  is
    parent : aliased Test_Widget;
    first, second : aliased Pointer_Probe;
    pane : Guiyom.Widget.Split_Pane.Split_Pane_Access :=
      Guiyom.Widget.Split_Pane.create(Guiyom.Widget.Split_Pane.Horizontal, 40);
    pane_widget : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(pane);
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>), others => <>);
    cancel : aliased Guiyom.Events.Event := (kind => Guiyom.Events.Mouse_Cancel, others => <>);
    reset : aliased Guiyom.Events.Event := (kind => Guiyom.Events.Input_Reset, others => <>);
    procedure cleanup is
    begin
      parent.on_input_reset(cancel'Access);
      -- Explicitly drain the descendant link even while this regression is red.
      Guiyom.Widget.on_input_reset(Guiyom.Widget.Object(pane.all), cancel'Access);
      pane.remove_child(first'Unchecked_Access);
      pane.remove_child(second'Unchecked_Access);
      parent.remove_child(pane_widget);
      Guiyom.Widget.destroy(pane_widget);
      pane := null;
    end cleanup;
  begin
    parent.add_child(pane_widget);
    pane.add_child(first'Unchecked_Access);
    pane.add_child(second'Unchecked_Access);
    pane.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
        vertical => (minimum => 0, maximum => Guiyom.unbounded_limit)));
    pane.arrange((0, 0, 100, 20));
    parent.on_button_press(press'Access);
    Clair.Test.Assertions.assert_true(reporter, first.armed, "Nested capture fixture must arm its leaf.");
    parent.dispatch_event(Guiyom.Events.Mouse_Cancel, cancel'Access);
    Clair.Test.Assertions.assert_true
      (reporter, not first.armed and then first.cancellations = 1,
       "Mouse_Cancel must traverse a container override and retire the captured leaf exactly once.");
    parent.on_button_press(press'Access);
    parent.dispatch_event(Guiyom.Events.Input_Reset, reset'Access);
    Clair.Test.Assertions.assert_true
      (reporter, not first.armed and then first.cancellations = 2,
       "Input_Reset must traverse the full retained captured chain after a fresh press.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_nested_capture_reset_reaches_leaf;

  procedure test_add_child_establishes_bidirectional_tree_link
    (reporter : in out Clair.Test.Reporter.Context)
  is
    parent : aliased Test_Widget;
    child  : aliased Test_Widget;
  begin
    parent.add_child (child'unchecked_access);

    Clair.Test.Assertions.assert_true
      (reporter,
       child.get_parent = parent'unchecked_access,
       "add must set the child parent pointer.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.has_child_for_test
         (parent, child'unchecked_access),
       "add must insert the child into the parent children list.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Tester.child_count_for_test (parent),
       1,
       "add must create exactly one parent children entry.");
  end test_add_child_establishes_bidirectional_tree_link;

  procedure test_remove_child_clears_bidirectional_tree_link
    (reporter : in out Clair.Test.Reporter.Context)
  is
    parent : aliased Test_Widget;
    child  : aliased Test_Widget;
  begin
    parent.add_child (child'unchecked_access);
    parent.remove_child (child'unchecked_access);

    Clair.Test.Assertions.assert_true
      (reporter,
       child.get_parent = null,
       "remove_child must clear the detached child's parent pointer.");

    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Widget.Tester.has_child_for_test
         (parent, child'unchecked_access),
       "remove_child must remove the child from the parent children list.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Tester.child_count_for_test (parent),
       0,
       "remove_child must leave no parent children entry.");
  end test_remove_child_clears_bidirectional_tree_link;

  procedure test_ordered_child_removal
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package WT renames Guiyom.Widget.Tester;
    parent, first, middle, last, absent : aliased Test_Widget;
    type Child_List is array (Positive range <>) of Guiyom.Widget.Widget_Access;
    children : constant Child_List :=
      [first'Unchecked_Access, middle'Unchecked_Access, last'Unchecked_Access];
    references : array (children'Range) of Natural;

    procedure check_order (expected : Child_List) is
      actual : Guiyom.Widget.Widget_Access;
      matches : Boolean;
    begin
      Clair.Test.Assertions.assert_equal_natural
        (reporter, WT.child_count_for_test(parent), expected'Length,
         "Exact removal and re-add preserve the number of owned children.");
      for index in expected'Range loop
        actual := WT.retain_child_for_test(parent, index);
        matches := actual = expected(index);
        if actual /= null then Guiyom.Widget.release_live(actual); end if;
        Clair.Test.Assertions.assert_true
          (reporter, matches and then
           expected(index).get_parent = parent'Unchecked_Access,
           "Ordered membership and parent links remain coherent.");
      end loop;
    end check_order;
  begin
    for child of children loop parent.add_child(child); end loop;
    for index in children'Range loop
      references(index) := WT.active_reference_count_for_test(children(index).all);
    end loop;
    check_order(children);

    parent.remove_child(middle'Unchecked_Access);
    Clair.Test.Assertions.assert_true
      (reporter, middle.get_parent = null, "Middle removal clears its parent.");
    check_order([first'Unchecked_Access, last'Unchecked_Access]);
    parent.add_child(middle'Unchecked_Access);
    check_order([first'Unchecked_Access, last'Unchecked_Access, middle'Unchecked_Access]);

    parent.remove_child(first'Unchecked_Access);
    Clair.Test.Assertions.assert_true
      (reporter, first.get_parent = null, "First removal clears its parent.");
    check_order([last'Unchecked_Access, middle'Unchecked_Access]);
    parent.add_child(first'Unchecked_Access);
    check_order([last'Unchecked_Access, middle'Unchecked_Access, first'Unchecked_Access]);

    parent.remove_child(first'Unchecked_Access);
    Clair.Test.Assertions.assert_true
      (reporter, first.get_parent = null, "Tail removal clears its parent.");
    parent.add_child(first'Unchecked_Access);
    parent.remove_child(absent'Unchecked_Access);
    parent.remove_child(null);
    -- Duplicate attachment exercises both the tail identity shortcut and
    -- unchanged forward lookup without creating a second ownership entry.
    parent.add_child(first'Unchecked_Access);
    parent.add_child(middle'Unchecked_Access);
    check_order([last'Unchecked_Access, middle'Unchecked_Access, first'Unchecked_Access]);
    Clair.Test.Assertions.assert_true
      (reporter, absent.get_parent = null, "Absent removal changes no foreign ownership.");
    for index in children'Range loop
      Clair.Test.Assertions.assert_equal_natural
        (reporter, WT.active_reference_count_for_test(children(index).all),
         references(index), "Membership observation and re-add leak no live holds.");
    end loop;
    for child of children loop parent.remove_child(child); end loop;
    Clair.Test.Assertions.assert_equal_natural
      (reporter, WT.child_count_for_test(parent), 0, "All exact children detach once.");
    parent.remove_child(absent'Unchecked_Access);
  end test_ordered_child_removal;

  procedure test_add_reparents_child_between_parents
    (reporter : in out Clair.Test.Reporter.Context)
  is
    old_parent : aliased Test_Widget;
    new_parent : aliased Test_Widget;
    child      : aliased Test_Widget;
  begin
    old_parent.add_child (child'unchecked_access);
    new_parent.add_child (child'unchecked_access);

    Clair.Test.Assertions.assert_true
      (reporter,
       child.get_parent = new_parent'unchecked_access,
       "add to a new parent must update the child parent pointer.");

    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Widget.Tester.has_child_for_test
         (old_parent, child'unchecked_access),
       "add to a new parent must remove the child from the old parent.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.has_child_for_test
         (new_parent, child'unchecked_access),
       "add to a new parent must insert the child into the new parent.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Tester.child_count_for_test (old_parent),
       0,
       "reparent must leave the old parent children list empty.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Tester.child_count_for_test (new_parent),
       1,
       "reparent must create one new parent children entry.");
  end test_add_reparents_child_between_parents;

  procedure test_focus_traversal_skips_hidden_subtree
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root          : aliased Test_Widget;
    first         : aliased Test_Widget;
    hidden_parent : aliased Test_Widget;
    hidden_child  : aliased Test_Widget;
    last          : aliased Test_Widget;
    focus         : Guiyom.Widget.Focus.Context;
    focused       : Guiyom.Widget.Widget_Access := null;
  begin
    first.set_focusable (True);
    hidden_child.set_focusable (True);
    last.set_focusable (True);

    root.add_child (first'unchecked_access);
    root.add_child (hidden_parent'unchecked_access);
    root.add_child (last'unchecked_access);
    hidden_parent.add_child (hidden_child'unchecked_access);
    hidden_parent.set_visible (False);

    focus.request_focus (first'unchecked_access);
    focus.advance_focus (root'unchecked_access, Guiyom.Widget.Focus.Next);
    focused := focus.get_focused_widget;

    Clair.Test.Assertions.assert_true
      (reporter,
       focused = last'unchecked_access,
       "Focus traversal must skip every descendant of a hidden Widget.");

    if focused /= null then
      Guiyom.Widget.release_live (focused);
      focused := null;
    end if;

    focus.advance_focus (root'unchecked_access, Guiyom.Widget.Focus.Previous);
    focused := focus.get_focused_widget;
    Clair.Test.Assertions.assert_true
      (reporter,
       focused = first'unchecked_access,
       "Reverse focus traversal must skip every descendant of a hidden " &
       "Widget.");

    if focused /= null then
      Guiyom.Widget.release_live (focused);
      focused := null;
    end if;

    focus.request_focus (last'unchecked_access);
    focus.advance_focus (root'unchecked_access, Guiyom.Widget.Focus.First);
    focused := focus.get_focused_widget;
    Clair.Test.Assertions.assert_true
      (reporter,
       focused = first'unchecked_access,
       "First focus traversal must select the first eligible Widget in scope.");

    if focused /= null then
      Guiyom.Widget.release_live (focused);
      focused := null;
    end if;

    focus.advance_focus (root'unchecked_access, Guiyom.Widget.Focus.Last);
    focused := focus.get_focused_widget;
    Clair.Test.Assertions.assert_true
      (reporter,
       focused = last'unchecked_access,
       "Last focus traversal must select the last eligible Widget in scope.");

    if focused /= null then
      Guiyom.Widget.release_live (focused);
      focused := null;
    end if;
    focus.clear;
  exception
    when others =>
      if focused /= null then
        Guiyom.Widget.release_live (focused);
      end if;
      focus.clear;
      raise;
  end test_focus_traversal_skips_hidden_subtree;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "parent disable after child completion",
       test_parent_disable_after_child_completion'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "parent replacement during child Closing",
       test_parent_replacement_during_child_closing'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "pointer lifecycle failure ownership",
       test_pointer_lifecycle_failure_ownership'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "exact pointer claim interleavings", test_exact_pointer_interleavings'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "retirement listener recapture", test_retirement_listener_recapture'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "nested capture reset reaches leaf",
       test_nested_capture_reset_reaches_leaf'Access);

    Clair.Test.Reporter.run_scenario
      (reporter, "capture replacement cancels displaced gesture",
       test_capture_replacement_cancels_old_gesture'Access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "add establishes bidirectional tree link",
       test_add_child_establishes_bidirectional_tree_link'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "remove_child clears bidirectional tree link",
       test_remove_child_clears_bidirectional_tree_link'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "ordered first middle tail and absent child removal",
       test_ordered_child_removal'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "add reparents child between parents",
       test_add_reparents_child_between_parents'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "focus traversal skips hidden subtree",
       test_focus_traversal_skips_hidden_subtree'access);

  end run;

end Tests.Widget_Hierarchy;

-- ============================================================================
-- tests-widget_lifecycle.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom.Widget;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Control_Tester;
with Guiyom.Widget.Window.Tester;
with Guiyom.Session;
with Guiyom.Session.Runtime_Fixture;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Protocol.Window_Control;
with Guiyom.Protocol.Window_Lifecycle;
with Interfaces;
with System;

package body Tests.Widget_Lifecycle is

  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter;
  use type Guiyom.Window_Handle;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Protocol.Window_Control.Control_Revision;

  destroy_count : aliased Natural := 0;

  procedure ignore_cleanup_progress
    (owner : System.Address; identity : Guiyom.Window_Identity; claim_id : Interfaces.Unsigned_64) is
    pragma Unreferenced (owner, identity, claim_id);
  begin
    null;
  end ignore_cleanup_progress;

  procedure test_child_waiter_keeps_registered_claim
    (reporter : in out Clair.Test.Reporter.Context)
  is
    old_waiter : constant Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter :=
      (owner => System.Null_Address, identity => 1, claim_id => 1, notify => ignore_cleanup_progress'Access);
    new_waiter : constant Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter :=
      (owner => System.Null_Address, identity => 1, claim_id => 2, notify => ignore_cleanup_progress'Access);
    finalized : aliased Natural := 0;
    parent : Guiyom.Widget.Widget_Access := Guiyom.Widget.Tester.create_probe (finalized'Unchecked_Access);
    child : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_waiter_replacement_probe (parent, new_waiter);
    procedure cleanup is
    begin
      if parent /= null then
        Guiyom.Widget.Tester.complete_waiter_probe_for_test (child.all);
        Guiyom.Widget.destroy (parent);
      end if;
    end cleanup;
  begin
    parent.add_child (child);
    Guiyom.Widget.Tester.set_destroy_waiter_for_test (parent.all, old_waiter);
    Guiyom.Widget.finalize (parent.all);
    Clair.Test.Assertions.assert_true
      (reporter, finalized = 0 and then
       Guiyom.Widget.Tester.registered_destroy_waiter_for_test (parent.all) = old_waiter,
       "A parent must propagate the claim actually registered by its child, even if a newer claim replaced parent input.");
    cleanup;
    Clair.Test.Assertions.assert_true
      (reporter, parent = null and then finalized = 1,
       "Exact old-claim proof must not prevent subsequent child and parent completion.");
  exception
    when others => cleanup; raise;
  end test_child_waiter_keeps_registered_claim;

  procedure test_destroy_transition_rejects_reentry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state          : Guiyom.Protocol.Widget_Lifecycle.State :=
                       Guiyom.Protocol.Widget_Lifecycle.Alive;
    should_destroy : Boolean := False;
  begin
    Guiyom.Protocol.Widget_Lifecycle.begin_destroy_locked
      (lifecycle      => state,
       should_destroy => should_destroy);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       should_destroy,
       True,
       "Alive widget lifecycle must allow the first destroy transition.");

    Guiyom.Protocol.Widget_Lifecycle.begin_destroy_locked
      (lifecycle      => state,
       should_destroy => should_destroy);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       should_destroy,
       False,
       "Destroying widget lifecycle must reject recursive destroy.");

    Guiyom.Protocol.Widget_Lifecycle.commit_destroy_locked (state);

    Guiyom.Protocol.Widget_Lifecycle.begin_destroy_locked
      (lifecycle      => state,
       should_destroy => should_destroy);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       should_destroy,
       False,
       "Destroyed widget lifecycle must reject duplicate destroy.");
  end test_destroy_transition_rejects_reentry;

  procedure test_destroy_commit_requires_destroying_state
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state  : Guiyom.Protocol.Widget_Lifecycle.State :=
               Guiyom.Protocol.Widget_Lifecycle.Alive;
    raised : Boolean := False;
  begin
    begin
      Guiyom.Protocol.Widget_Lifecycle.commit_destroy_locked (state);
    exception
      when Program_Error =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised,
       True,
       "Destroy commit must reject unmatched lifecycle state.");
  end test_destroy_commit_requires_destroying_state;

  procedure test_destroy_cascades_to_children_once
    (reporter : in out Clair.Test.Reporter.Context)
  is
    parent : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (destroy_count'access);
    child1 : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (destroy_count'access);
    child2 : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (destroy_count'access);
  begin
    destroy_count := 0;

    parent.add_child (child1);
    parent.add_child (child2);

    Guiyom.Widget.destroy (parent);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       destroy_count,
       3,
       "Parent destroy must cleanup each subtree widget exactly once.");

    Clair.Test.Assertions.assert_equal_address
      (reporter,
       (if parent = null then System.NULL_ADDRESS else parent.all'address),
       System.NULL_ADDRESS,
       "Heap-owned destroy must clear the caller access value.");
  end test_destroy_cascades_to_children_once;

  procedure test_heap_destroy_nulls_access_value
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget : Guiyom.Widget.Widget_Access
           := Guiyom.Widget.Tester.create_probe (destroy_count'access);
  begin
    destroy_count := 0;

    Guiyom.Widget.destroy (widget);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       destroy_count,
       1,
       "Heap-owned destroy must invoke the widget cleanup hook once.");

    Clair.Test.Assertions.assert_equal_address
      (reporter,
       (if widget = null then System.NULL_ADDRESS else widget.all'address),
       System.NULL_ADDRESS,
       "Heap-owned destroy must null the destroyed access value.");
  end test_heap_destroy_nulls_access_value;

  procedure test_heap_destroy_reclaims_after_finalize
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (destroy_count'access);
  begin
    destroy_count := 0;

    widget.all.finalize;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       destroy_count,
       1,
       "Finalize must invoke cleanup once.");

    Guiyom.Widget.destroy (widget);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       destroy_count,
       1,
       "Access destroy after finalize must not run finalize again.");

    Clair.Test.Assertions.assert_equal_address
      (reporter,
       (if widget = null then System.NULL_ADDRESS else widget.all'address),
       System.NULL_ADDRESS,
       "Access destroy after finalize must clear heap access value.");
  end test_heap_destroy_reclaims_after_finalize;

  procedure test_heap_destroy_ignores_listener_reclaim_flag
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (destroy_count'access);
  begin
    destroy_count := 0;

    Guiyom.Widget.Tester.set_pending_listener_reclaim_for_test
      (self  => widget.all,
       state => True);

    Guiyom.Widget.destroy (widget);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       destroy_count,
       1,
       "Heap destroy must still dispatch cleanup when listener reclaim is " &
       "pending.");

    Clair.Test.Assertions.assert_equal_address
      (reporter,
       (if widget = null then System.NULL_ADDRESS else widget.all'address),
       System.NULL_ADDRESS,
       "Heap destroy must clear access even when listener reclaim was " &
       "pending.");
  end test_heap_destroy_ignores_listener_reclaim_flag;

  procedure test_detach_clears_captured_child
    (reporter : in out Clair.Test.Reporter.Context)
  is
    parent  : Guiyom.Widget.Widget_Access
            := Guiyom.Widget.Tester.create_probe (destroy_count'access);
    child   : Guiyom.Widget.Widget_Access
            := Guiyom.Widget.Tester.create_probe (destroy_count'access);
  begin
    parent.add_child (child);

    Guiyom.Widget.Tester.set_captured_widget_for_test
      (self  => parent.all,
       child => child);

    parent.remove_child (child);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Widget.Tester.has_captured_widget_for_test
         (parent.all),
       False,
       "Detaching a captured child must clear parent capture state.");

    Guiyom.Widget.destroy (child);
    Guiyom.Widget.destroy (parent);
  end test_detach_clears_captured_child;

  procedure test_finalize_reentry_does_not_replay_phase
    (reporter : in out Clair.Test.Reporter.Context)
  is
    pre_count  : aliased Natural := 0;
    post_count : aliased Natural := 0;
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_retrying_finalize_probe
        (pre_count'access, post_count'access, False, False, True);
  begin
    Guiyom.Widget.destroy (widget);

    Clair.Test.Assertions.assert_true
      (reporter, widget = null,
       "Reentrant finalize must not prevent outer destruction completion.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, pre_count, 1,
       "Reentrant finalize must not replay the active pre-child hook.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, post_count, 1,
       "Outer finalizer must continue to the post-child hook exactly once.");
  end test_finalize_reentry_does_not_replay_phase;

  procedure test_finalize_resumes_pre_child_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    pre_count  : aliased Natural := 0;
    post_count : aliased Natural := 0;
    failed     : Boolean := False;
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_retrying_finalize_probe
        (pre_count'access, post_count'access, True, False);
  begin
    begin
      Guiyom.Widget.destroy (widget);
    exception
      when Program_Error =>
        failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter, failed and then widget /= null,
       "Pre-child failure must preserve owning access for retry.");
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Tester.try_acquire_for_test (widget.all),
       "Destroying Widget must reject new LCBS admission without exception.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, pre_count, 1,
       "Pre-child hook must run once before the injected failure.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, post_count, 0,
       "Post-child hook must not run before pre-child retry succeeds.");

    Guiyom.Widget.destroy (widget);

    Clair.Test.Assertions.assert_true
      (reporter, widget = null,
       "Pre-child retry must complete logical destruction and consume " &
       "ownership.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, pre_count, 2,
       "Pre-child retry must resume the failed phase exactly once.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, post_count, 1,
       "Post-child hook must run once after pre-child recovery.");
  end test_finalize_resumes_pre_child_failure;

  procedure test_parent_finalize_retains_failed_child
    (reporter : in out Clair.Test.Reporter.Context)
  is
    child_pre_count       : aliased Natural := 0;
    child_post_count      : aliased Natural := 0;
    failed                : Boolean := False;
    parent : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (destroy_count'access);
    child : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_retrying_finalize_probe
        (child_pre_count'access, child_post_count'access, True, False);
  begin
    destroy_count := 0;
    parent.all.add_child (child);
    child := null;

    begin
      Guiyom.Widget.destroy (parent);
    exception
      when Program_Error =>
        failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter, failed and then parent /= null,
       "Parent must retain ownership when child finalization is interrupted.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, destroy_count, 0,
       "Parent resources must not finalize before the failed child completes.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, child_pre_count, 1,
       "Child pre-hook must record the failed first attempt.");

    Guiyom.Widget.destroy (parent);

    Clair.Test.Assertions.assert_true
      (reporter, parent = null,
       "Parent retry must consume ownership after child completion.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, child_pre_count, 2,
       "Parent retry must resume the failed child phase.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, child_post_count, 1,
       "Child post-hook must run once after recovery.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, destroy_count, 1,
       "Parent post-child resources must finalize exactly once.");
  end test_parent_finalize_retains_failed_child;

  procedure test_finalize_resumes_post_child_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    pre_count  : aliased Natural := 0;
    post_count : aliased Natural := 0;
    failed     : Boolean := False;
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_retrying_finalize_probe
        (pre_count'access, post_count'access, False, True);
  begin
    begin
      Guiyom.Widget.destroy (widget);
    exception
      when Program_Error =>
        failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter, failed and then widget /= null,
       "Post-child failure must preserve owning access for retry.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, pre_count, 1,
       "Completed pre-child phase must not be replayed after later failure.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, post_count, 1,
       "Post-child hook must record the injected failed attempt.");

    Guiyom.Widget.destroy (widget);

    Clair.Test.Assertions.assert_true
      (reporter, widget = null,
       "Post-child retry must complete logical destruction and consume " &
       "ownership.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, pre_count, 1,
       "Post-child retry must not replay the completed pre-child phase.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, post_count, 2,
       "Post-child retry must resume only the failed phase.");
  end test_finalize_resumes_post_child_failure;

  procedure test_finalize_closes_admission_before_derived_hook
    (reporter : in out Clair.Test.Reporter.Context)
  is
    finalize_count     : aliased Natural := 0;
    teardown_saw_alive : aliased Boolean := False;
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_teardown_admission_probe
        (finalize_count'access, teardown_saw_alive'access);
  begin
    widget.all.finalize;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       teardown_saw_alive,
       False,
       "Direct finalize must close Alive admission before derived hooks.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       finalize_count,
       1,
       "Direct finalize must invoke the derived teardown hook exactly once.");

    Guiyom.Widget.destroy (widget);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       finalize_count,
       1,
       "Destroy after direct finalize must not repeat derived teardown.");
  end test_finalize_closes_admission_before_derived_hook;

  procedure test_destroy_closes_admission_before_derived_hook
    (reporter : in out Clair.Test.Reporter.Context)
  is
    finalize_count     : aliased Natural := 0;
    teardown_saw_alive : aliased Boolean := False;
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_teardown_admission_probe
        (finalize_count'access, teardown_saw_alive'access);
  begin
    Guiyom.Widget.destroy (widget);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       teardown_saw_alive,
       False,
       "Derived teardown must begin only after Alive admission closes.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       finalize_count,
       1,
       "Derived teardown admission probe must finalize exactly once.");
  end test_destroy_closes_admission_before_derived_hook;

  procedure test_selector_destroy_remains_finalize_alias
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget : Guiyom.Widget.Widget_Access
           := Guiyom.Widget.Tester.create_probe (destroy_count'access);
  begin
    destroy_count := 0;

    Guiyom.Widget.destroy (widget);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       destroy_count,
       1,
       "Selector destroy must remain compatible with public logical finalize.");

    Guiyom.Widget.destroy (widget);
  end test_selector_destroy_remains_finalize_alias;

  procedure test_window_destroy_captures_destroying_revision
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    win                 : Guiyom.Widget.Window.Handle
                        := Guiyom.Widget.Window.NULL_HANDLE;
    retained_window     : Guiyom.Widget.Widget_Access := null;
    session_initialized : Boolean := False;
    snapshot            : Guiyom.Widget.Window.Control_Tester
                            .Control_State_Snapshot;

    procedure cleanup is
    begin
      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
      end if;

      if retained_window /= null then
        Guiyom.Widget.release_live (retained_window);
        retained_window := null;
      end if;

      if session_initialized then
        Guiyom.Session.Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Runtime_Fixture.initialize (session);
    session_initialized := True;

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(320),
                 height => Guiyom.Extent(240)),
              title               => "Destroy Revision Test");

    win.set_visible (True);

    retained_window :=
      Guiyom.Widget.Window.Tester.retain_widget_for_test (win);
    Guiyom.Widget.Window.destroy (win);
    Guiyom.Widget.Window.Control_Tester.capture_control_state
      (retained_window, snapshot);

    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.lifecycle =
         Guiyom.Protocol.Widget_Lifecycle.Destroyed and then
       snapshot.revision = 2 and then
       snapshot.handle = Guiyom.NULL_WINDOW_HANDLE and then
       win.is_null,
       "Window destroy must capture revision 2 while Destroying and " &
       "complete logical destruction.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_window_destroy_captures_destroying_revision;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Nested teardown preserves the actually registered cleanup claim",
       test_child_waiter_keeps_registered_claim'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget lifecycle rejects recursive destroy",
       test_destroy_transition_rejects_reentry'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget lifecycle commit requires destroying state",
       test_destroy_commit_requires_destroying_state'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget destroy cascades to children exactly once",
       test_destroy_cascades_to_children_once'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget heap destroy clears access value",
       test_heap_destroy_nulls_access_value'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget heap destroy reclaims after finalize",
       test_heap_destroy_reclaims_after_finalize'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget heap destroy ignores listener reclaim flag",
       test_heap_destroy_ignores_listener_reclaim_flag'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget detach clears captured child",
       test_detach_clears_captured_child'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget finalize reentry does not replay phase",
       test_finalize_reentry_does_not_replay_phase'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget finalize resumes pre-child failure",
       test_finalize_resumes_pre_child_failure'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Parent finalize retains interrupted child",
       test_parent_finalize_retains_failed_child'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget finalize resumes post-child failure",
       test_finalize_resumes_post_child_failure'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget finalize closes admission before derived hook",
       test_finalize_closes_admission_before_derived_hook'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget destroy closes admission before derived hook",
       test_destroy_closes_admission_before_derived_hook'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget selector destroy remains finalize-compatible",
       test_selector_destroy_remains_finalize_alias'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window destroy captures revision after Destroying transition",
       test_window_destroy_captures_destroying_revision'access);

  end run;

end Tests.Widget_Lifecycle;

-- ============================================================================
-- tests-expander_lifecycle.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom.Widget;
with Guiyom.Widget.Expander;
with Guiyom.Widget.Expander.Tester;
with Guiyom.Widget.Label;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.Tester;

package body Tests.Expander_Lifecycle is

  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Widget.Expander.Expander_Access;

  type Boolean_Access is access all Boolean;

  type Reentrant_Content_Probe is new Guiyom.Widget.Object with record
    owner    : Guiyom.Widget.Expander.Expander_Access := null;
    rejected : Boolean_Access := null;
  end record;

  type Reentrant_Content_Probe_Access is access all Reentrant_Content_Probe;

  overriding procedure on_destroying (self : in out Reentrant_Content_Probe) is
  begin
    if self.owner = null or else self.rejected = null then
      raise Program_Error with
        "Expander reentry probe is missing its test-owned state";
    end if;

    begin
      self.owner.set_content (null);
    exception
      when Program_Error =>
        self.rejected.all := True;
    end;
  end on_destroying;

  function create_reentrant_content_probe
    (owner    : Guiyom.Widget.Expander.Expander_Access;
     rejected : access Boolean) return Guiyom.Widget.Widget_Access
  is
    probe : constant Reentrant_Content_Probe_Access :=
      new Reentrant_Content_Probe;
  begin
    probe.owner    := owner;
    probe.rejected := rejected.all'unchecked_access;
    return Guiyom.Widget.Widget_Access(probe);
  end create_reentrant_content_probe;

  function current_content
    (expander : Guiyom.Widget.Expander.Expander_Access)
     return Guiyom.Widget.Widget_Access
  is
    header  : Guiyom.Coord;
    title   : Guiyom.Widget.Label.Label_Access;
    content : Guiyom.Widget.Widget_Access;
  begin
    Guiyom.Widget.Expander.Tester.capture_children_for_test
      (expander.all, header, title, content);
    return content;
  end current_content;

  procedure destroy_expander
    (expander : in out Guiyom.Widget.Expander.Expander_Access)
  is
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(expander);
  begin
    if widget /= null then
      Guiyom.Widget.destroy (widget);
      expander := null;
    end if;
  end destroy_expander;

  procedure test_external_detach_and_reparent_clear_content
    (reporter : in out Clair.Test.Reporter.Context)
  is
    expander : Guiyom.Widget.Expander.Expander_Access :=
      Guiyom.Widget.Expander.create ("Owner");
    other_parent : Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    first  : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create ("First"));
    second : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create ("Second"));
    other_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(other_parent);
  begin
    expander.set_content (first);
    other_parent.add_child (first);

    Clair.Test.Assertions.assert_true
      (reporter,
       current_content (expander) = null and then
       first.get_parent = other_widget,
       "Reparenting Expander content must clear the old content metadata.");

    expander.set_expanded (True);
    first.set_visible (True);
    expander.set_expanded (False);
    Clair.Test.Assertions.assert_true
      (reporter,
       first.is_visible,
       "An Expander must not mutate a child after that content is reparented.");

    expander.set_content (second);
    Guiyom.Widget.Object(expander.all).remove_child (second);
    Clair.Test.Assertions.assert_true
      (reporter,
       current_content (expander) = null and then second.get_parent = null,
       "Direct content removal must clear Expander content metadata.");

    Guiyom.Widget.destroy (second);
    destroy_expander (expander);
    Guiyom.Widget.destroy (other_widget);
    other_parent := null;
  exception
    when others =>
      if second /= null and then second.get_parent = null then
        Guiyom.Widget.destroy (second);
      end if;
      destroy_expander (expander);
      if other_widget /= null then
        Guiyom.Widget.destroy (other_widget);
        other_parent := null;
      end if;
      raise;
  end test_external_detach_and_reparent_clear_content;

  procedure test_interrupted_old_content_cleanup_is_retryable
    (reporter : in out Clair.Test.Reporter.Context)
  is
    pre_count  : aliased Natural := 0;
    post_count : aliased Natural := 0;
    expander   : Guiyom.Widget.Expander.Expander_Access :=
      Guiyom.Widget.Expander.create ("Retry");
    old_content : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_retrying_finalize_probe
        (pre_count'access, post_count'access, True, False);
    new_content : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create ("New"));
    failed : Boolean := False;
  begin
    expander.set_content (old_content);
    old_content := null;

    begin
      expander.set_content (new_content);
    exception
      when Program_Error =>
        failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       failed and then current_content (expander) = null and then
       new_content.get_parent = null,
       "Interrupted old-content cleanup must not publish the replacement.");
    Clair.Test.Assertions.assert_true
      (reporter, pre_count = 1 and then post_count = 0,
       "The first replacement must preserve the interrupted child phase.");

    expander.set_content (new_content);
    Clair.Test.Assertions.assert_true
      (reporter,
       current_content (expander) = new_content and then
       pre_count = 2 and then post_count = 1,
       "A later replacement must resume pending cleanup before adoption.");
    new_content := null;

    destroy_expander (expander);
  exception
    when others =>
      if new_content /= null and then new_content.get_parent = null then
        Guiyom.Widget.destroy (new_content);
      end if;
      destroy_expander (expander);
      raise;
  end test_interrupted_old_content_cleanup_is_retryable;

  procedure test_finalization_resumes_pending_content_cleanup
    (reporter : in out Clair.Test.Reporter.Context)
  is
    pre_count  : aliased Natural := 0;
    post_count : aliased Natural := 0;
    expander   : Guiyom.Widget.Expander.Expander_Access :=
      Guiyom.Widget.Expander.create ("Finalize retry");
    old_content : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_retrying_finalize_probe
        (pre_count'access, post_count'access, True, False);
    replacement : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create ("Unused"));
    failed : Boolean := False;
  begin
    expander.set_content (old_content);
    old_content := null;

    begin
      expander.set_content (replacement);
    exception
      when Program_Error =>
        failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter, failed and then current_content (expander) = null,
       "Failed replacement must leave pending cleanup owned by the Expander.");

    destroy_expander (expander);
    Clair.Test.Assertions.assert_true
      (reporter,
       expander = null and then pre_count = 2 and then post_count = 1,
       "Expander finalization must resume and consume pending child cleanup.");

    Guiyom.Widget.destroy (replacement);
  exception
    when others =>
      if replacement /= null and then replacement.get_parent = null then
        Guiyom.Widget.destroy (replacement);
      end if;
      destroy_expander (expander);
      raise;
  end test_finalization_resumes_pending_content_cleanup;

  procedure test_reentrant_content_change_fails_fast
    (reporter : in out Clair.Test.Reporter.Context)
  is
    rejected : aliased Boolean := False;
    expander : Guiyom.Widget.Expander.Expander_Access :=
      Guiyom.Widget.Expander.create ("Reentry");
    old_content : Guiyom.Widget.Widget_Access :=
      create_reentrant_content_probe (expander, rejected'access);
    replacement : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create ("Replacement"));
  begin
    expander.set_content (old_content);
    old_content := null;

    expander.set_content (replacement);
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then current_content (expander) = replacement,
       "Content cleanup reentry must fail fast without blocking replacement.");
    replacement := null;

    destroy_expander (expander);
  exception
    when others =>
      if replacement /= null and then replacement.get_parent = null then
        Guiyom.Widget.destroy (replacement);
      end if;
      destroy_expander (expander);
      raise;
  end test_reentrant_content_change_fails_fast;

  procedure test_destroying_expander_rejects_adoption_without_reparent
    (reporter : in out Clair.Test.Reporter.Context)
  is
    expander : Guiyom.Widget.Expander.Expander_Access :=
      Guiyom.Widget.Expander.create ("Closing");
    parent : Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    parent_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(parent);
    child : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create ("Owned elsewhere"));
    rejected : Boolean := False;
  begin
    parent.add_child (child);
    Guiyom.Widget.Tester.begin_finalization_for_test (expander.all);

    begin
      expander.set_content (child);
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then child.get_parent = parent_widget,
       "Destroying Expander admission must fail before reparenting a child.");

    destroy_expander (expander);
    Guiyom.Widget.destroy (parent_widget);
    parent := null;
  exception
    when others =>
      destroy_expander (expander);
      if parent_widget /= null then
        Guiyom.Widget.destroy (parent_widget);
        parent := null;
      end if;
      raise;
  end test_destroying_expander_rejects_adoption_without_reparent;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "external detach and reparent clear Expander content",
       test_external_detach_and_reparent_clear_content'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "interrupted old content cleanup is retryable",
       test_interrupted_old_content_cleanup_is_retryable'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Expander finalization resumes pending content cleanup",
       test_finalization_resumes_pending_content_cleanup'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "content cleanup reentry fails fast",
       test_reentrant_content_change_fails_fast'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Destroying Expander rejects content adoption before reparent",
       test_destroying_expander_rejects_adoption_without_reparent'access);
  end run;

end Tests.Expander_Lifecycle;

-- ============================================================================
-- tests-menu_snapshots.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom.Actions;
with Guiyom.Menus;
with Guiyom.Menus.Snapshots;
with Guiyom.Menus.Tester;
with System;
with System.Address_To_Access_Conversions;

package body Tests.Menu_Snapshots is

  use type Guiyom.Actions.Action_Access;
  use type Guiyom.Menus.Item_Kind;
  use type Guiyom.Menus.Menu_Model_Access;

  type Snapshot_Access is access all Guiyom.Menus.Snapshots.Snapshot;

  type Callback_State is record
    execution_count : Natural := 0;
    destroy_count   : Natural := 0;
    snapshot        : Snapshot_Access := null;
  end record;

  package State_Conversions is new System.Address_To_Access_Conversions
    (Callback_State);

  function to_address (value : access Callback_State) return System.Address is
  begin
    return State_Conversions.to_address
      (State_Conversions.Object_Pointer (value));
  end to_address;

  procedure on_execute (user_data : System.Address)
  is
    state : constant State_Conversions.Object_Pointer :=
      State_Conversions.to_pointer (user_data);
  begin
    state.execution_count := state.execution_count + 1;
    if state.snapshot /= null then
      Guiyom.Menus.Snapshots.clear (state.snapshot.all);
    end if;
  end on_execute;

  procedure on_destroy (user_data : System.Address)
  is
    state : constant State_Conversions.Object_Pointer :=
      State_Conversions.to_pointer (user_data);
  begin
    state.destroy_count := state.destroy_count + 1;
  end on_destroy;

  procedure test_snapshot_outlives_menu
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state    : aliased Callback_State;
    root     : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    child    : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action_a : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create
        ("A", on_execute'access, to_address (state'unchecked_access),
         on_destroy'access);
    action_b : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create ("B", null);
    snapshot : Guiyom.Menus.Snapshots.Snapshot;
    held     : Guiyom.Actions.Action_Access := null;
  begin
    Guiyom.Actions.set_enabled (action_b.all, False);
    Guiyom.Menus.append_item (root.all, "Root action", action_a);
    action_a := null;
    Guiyom.Menus.append_submenu (root.all, "Child", child);
    Guiyom.Menus.append_item (child.all, "Child action", action_b);
    action_b := null;
    Guiyom.Menus.append_separator (root.all);

    Guiyom.Menus.Snapshots.capture (snapshot, root);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Menus.Snapshots.length (snapshot) = 4 and then
       Guiyom.Menus.Snapshots.kind_at (snapshot, 1) = Guiyom.Menus.Action_Item and then
       Guiyom.Menus.Snapshots.label_at (snapshot, 1) = "Root action" and then
       Guiyom.Menus.Snapshots.parent_position_at (snapshot, 1) = 0 and then
       Guiyom.Menus.Snapshots.kind_at (snapshot, 2) = Guiyom.Menus.Submenu and then
       Guiyom.Menus.Snapshots.parent_position_at (snapshot, 2) = 0 and then
       Guiyom.Menus.Snapshots.kind_at (snapshot, 3) = Guiyom.Menus.Separator and then
       Guiyom.Menus.Snapshots.parent_position_at (snapshot, 3) = 0 and then
       Guiyom.Menus.Snapshots.label_at (snapshot, 4) = "Child action" and then
       Guiyom.Menus.Snapshots.parent_position_at (snapshot, 4) = 2 and then
       not Guiyom.Menus.Snapshots.enabled_at (snapshot, 4) and then
       Guiyom.Menus.Snapshots.direct_child_count (snapshot, 0) = 3 and then
       Guiyom.Menus.Snapshots.direct_child_position_at (snapshot, 0, 1) = 1 and then
       Guiyom.Menus.Snapshots.direct_child_position_at (snapshot, 0, 3) = 3 and then
       Guiyom.Menus.Snapshots.direct_child_count (snapshot, 2) = 1 and then
       Guiyom.Menus.Snapshots.direct_child_position_at (snapshot, 2, 1) = 4,
       "Menu snapshot must deep-copy ordered semantics and immutable direct-child topology.");

    Guiyom.Menus.destroy (root);
    child := null;
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, state.destroy_count = 0, True,
       "Snapshot Action holds must outlive destruction of the source Menu tree.");

    Guiyom.Menus.Snapshots.retain_action_at (snapshot, 1, held);
    Guiyom.Actions.execute (held.all);
    Guiyom.Actions.release (held);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.execution_count = 1 and then state.destroy_count = 0 and then
       not Guiyom.Menus.Snapshots.is_empty (snapshot),
       "A callback-duration hold must not consume the Snapshot's own Action reference.");

    Guiyom.Menus.Snapshots.clear (snapshot);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.destroy_count = 1 and then Guiyom.Menus.Snapshots.is_empty (snapshot),
       "Clearing the final Snapshot Action hold must complete destruction exactly once.");
  exception
    when others =>
      if held /= null then
        Guiyom.Actions.release (held);
      end if;
      begin
        Guiyom.Menus.Snapshots.clear (snapshot);
      exception
        when others => null;
      end;
      if root /= null then
        Guiyom.Menus.destroy (root);
        child := null;
      end if;
      if action_a /= null then
        Guiyom.Actions.release (action_a);
      end if;
      if action_b /= null then
        Guiyom.Actions.release (action_b);
      end if;
      raise;
  end test_snapshot_outlives_menu;

  procedure test_subtree_copy_remaps_and_owns_actions
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state : aliased Callback_State;
    root : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    selected : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    nested : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    unrelated : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action_a : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create
        ("A", null, to_address (state'unchecked_access), on_destroy'access);
    action_b : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create
        ("B", null, to_address (state'unchecked_access), on_destroy'access);
    source : Guiyom.Menus.Snapshots.Snapshot;
    target : Guiyom.Menus.Snapshots.Snapshot;
    selected_position : Positive := 1;
  begin
    Guiyom.Menus.append_item (selected.all, "A", action_a);
    action_a := null;
    Guiyom.Menus.append_item (nested.all, "B", action_b);
    action_b := null;
    Guiyom.Menus.append_submenu (selected.all, "Nested", nested);
    Guiyom.Menus.append_separator (unrelated.all);
    Guiyom.Menus.append_submenu (root.all, "Selected", selected);
    Guiyom.Menus.append_submenu (root.all, "Unrelated", unrelated);

    Guiyom.Menus.Snapshots.capture (source, root);
    selected_position :=
      Guiyom.Menus.Snapshots.direct_child_position_at (source, 0, 1);
    Guiyom.Menus.Snapshots.copy_subtree
      (target, source, Natural(selected_position));

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Menus.Snapshots.length (target) = 3 and then
       Guiyom.Menus.Snapshots.direct_child_count (target, 0) = 2 and then
       Guiyom.Menus.Snapshots.kind_at (target, 1) = Guiyom.Menus.Action_Item and then
       Guiyom.Menus.Snapshots.kind_at (target, 2) = Guiyom.Menus.Submenu and then
       Guiyom.Menus.Snapshots.parent_position_at (target, 1) = 0 and then
       Guiyom.Menus.Snapshots.parent_position_at (target, 2) = 0 and then
       Guiyom.Menus.Snapshots.direct_child_count (target, 2) = 1 and then
       Guiyom.Menus.Snapshots.direct_child_position_at (target, 2, 1) = 3 and then
       Guiyom.Menus.Snapshots.parent_position_at (target, 3) = 2 and then
       Guiyom.Menus.Snapshots.label_at (target, 3) = "B",
       "Subtree copy must omit unrelated topology and remap the selected parent to target root position zero.");

    Guiyom.Menus.Snapshots.clear (source);
    Guiyom.Menus.destroy (root);
    selected := null;
    nested := null;
    unrelated := null;

    Clair.Test.Assertions.assert_true
      (reporter,
       state.destroy_count = 0,
       "Projected Snapshot must independently retain every Action in the selected subtree after source teardown.");

    Guiyom.Menus.Snapshots.clear (target);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.destroy_count = 2,
       "Clearing the projected Snapshot must release its two Action holds exactly once.");
  exception
    when others =>
      begin
        Guiyom.Menus.Snapshots.clear (target);
      exception
        when others =>
          null;
      end;
      begin
        Guiyom.Menus.Snapshots.clear (source);
      exception
        when others =>
          null;
      end;
      if root /= null then
        Guiyom.Menus.destroy (root);
        selected := null;
        nested := null;
        unrelated := null;
      end if;
      if action_a /= null then
        Guiyom.Actions.release (action_a);
      end if;
      if action_b /= null then
        Guiyom.Actions.release (action_b);
      end if;
      raise;
  end test_subtree_copy_remaps_and_owns_actions;

  procedure test_reentrant_snapshot_clear
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state    : aliased Callback_State;
    root     : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action   : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create
        ("clear", on_execute'access, to_address (state'unchecked_access),
         on_destroy'access);
    snapshot : aliased Guiyom.Menus.Snapshots.Snapshot;
    held     : Guiyom.Actions.Action_Access := null;
  begin
    Guiyom.Menus.append_item (root.all, "Clear snapshot", action);
    action := null;
    Guiyom.Menus.Snapshots.capture (snapshot, root);
    Guiyom.Menus.destroy (root);

    state.snapshot := snapshot'unchecked_access;
    Guiyom.Menus.Snapshots.retain_action_at (snapshot, 1, held);
    Guiyom.Actions.execute (held.all);

    Clair.Test.Assertions.assert_true
      (reporter,
       state.execution_count = 1 and then
       Guiyom.Menus.Snapshots.is_empty (snapshot) and then
       state.destroy_count = 0,
       "Reentrant snapshot replacement must not reclaim an admitted Action callback hold.");

    Guiyom.Actions.release (held);
    state.snapshot := null;
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, state.destroy_count = 1, True,
       "The callback-duration Action hold must release after callback return.");
  exception
    when others =>
      state.snapshot := null;
      if held /= null then
        Guiyom.Actions.release (held);
      end if;
      begin
        Guiyom.Menus.Snapshots.clear (snapshot);
      exception
        when others => null;
      end;
      if root /= null then
        Guiyom.Menus.destroy (root);
      end if;
      if action /= null then
        Guiyom.Actions.release (action);
      end if;
      raise;
  end test_reentrant_snapshot_clear;


  procedure test_capture_failure_releases_acquired_holds
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state    : aliased Callback_State;
    root     : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    child    : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action   : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create
        ("rollback", null, to_address (state'unchecked_access),
         on_destroy'access);
    snapshot : Guiyom.Menus.Snapshots.Snapshot;
    rejected : Boolean := False;
  begin
    Guiyom.Menus.append_item (root.all, "Retained before failure", action);
    action := null;
    Guiyom.Menus.append_submenu (root.all, "Malformed child", child);

    -- The root still structurally owns child, but provenance no longer agrees.
    -- Snapshot capture first retains the Action, then rejects the queued child.
    Guiyom.Menus.Tester.clear_parent_for_test (child);
    begin
      Guiyom.Menus.Snapshots.capture (snapshot, root);
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then
       Guiyom.Menus.Snapshots.is_empty (snapshot) and then
       state.destroy_count = 0,
       "Failed capture must roll back every Action hold acquired before provenance rejection.");

    Guiyom.Menus.destroy (root);
    child := null;
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, state.destroy_count = 1, True,
       "After Snapshot rollback the source Menu must retain exactly its original Action ownership.");
  exception
    when others =>
      begin
        Guiyom.Menus.Snapshots.clear (snapshot);
      exception
        when others => null;
      end;
      if root /= null then
        Guiyom.Menus.destroy (root);
        child := null;
      end if;
      if action /= null then
        Guiyom.Actions.release (action);
      end if;
      raise;
  end test_capture_failure_releases_acquired_holds;

  procedure test_snapshot_depth_bound
    (reporter : in out Clair.Test.Reporter.Context)
  is
    snapshot : Guiyom.Menus.Snapshots.Snapshot;

    function build_chain
      (depth : Positive) return Guiyom.Menus.Menu_Model_Access
    is
      root   : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
      cursor : Guiyom.Menus.Menu_Model_Access := root;
    begin
      for level in 1 .. depth loop
        declare
          child : constant Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
        begin
          Guiyom.Menus.append_submenu
            (cursor.all, "Level" & Positive'image (level), child);
          cursor := child;
        end;
      end loop;
      return root;
    exception
      when others =>
        Guiyom.Menus.destroy (root);
        raise;
    end build_chain;

    root : Guiyom.Menus.Menu_Model_Access :=
      build_chain (Guiyom.Menus.Snapshots.MAX_NESTING_DEPTH);
    rejected : Boolean := False;
  begin
    Guiyom.Menus.Snapshots.capture (snapshot, root);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Menus.Snapshots.length (snapshot) =
         Guiyom.Menus.Snapshots.MAX_NESTING_DEPTH and then
       Guiyom.Menus.Snapshots.direct_child_count (snapshot, 0) = 1,
       "Snapshot capture must admit the exact nesting-depth safety bound iteratively.");

    Guiyom.Menus.Snapshots.clear (snapshot);
    Guiyom.Menus.destroy (root);
    root := build_chain (Guiyom.Menus.Snapshots.MAX_NESTING_DEPTH + 1);

    begin
      Guiyom.Menus.Snapshots.capture (snapshot, root);
    exception
      when Constraint_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then Guiyom.Menus.Snapshots.is_empty (snapshot),
       "One-past nesting depth must be rejected transactionally with no partial Snapshot.");

    Guiyom.Menus.destroy (root);
  exception
    when others =>
      begin
        Guiyom.Menus.Snapshots.clear (snapshot);
      exception
        when others =>
          null;
      end;
      Guiyom.Menus.destroy (root);
      raise;
  end test_snapshot_depth_bound;

  procedure test_snapshot_label_bound
    (reporter : in out Clair.Test.Reporter.Context)
  is
    snapshot : Guiyom.Menus.Snapshots.Snapshot;
    root : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    rejected : Boolean := False;
    max_label : constant String
      (1 .. Guiyom.Menus.Snapshots.MAX_LABEL_BYTES) := [others => 'L'];
    over_label : constant String
      (1 .. Guiyom.Menus.Snapshots.MAX_LABEL_BYTES + 1) := [others => 'L'];
  begin
    Guiyom.Menus.append_item (root.all, max_label, null);
    Guiyom.Menus.Snapshots.capture (snapshot, root);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Menus.Snapshots.length (snapshot) = 1 and then
       Guiyom.Menus.Snapshots.label_at (snapshot, 1)'length =
         Guiyom.Menus.Snapshots.MAX_LABEL_BYTES,
       "Snapshot capture must admit a label at the exact byte safety bound.");

    Guiyom.Menus.Snapshots.clear (snapshot);
    Guiyom.Menus.destroy (root);
    root := Guiyom.Menus.create;
    Guiyom.Menus.append_item (root.all, over_label, null);

    begin
      Guiyom.Menus.Snapshots.capture (snapshot, root);
    exception
      when Constraint_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then Guiyom.Menus.Snapshots.is_empty (snapshot),
       "One-past label bytes must be rejected transactionally.");

    Guiyom.Menus.destroy (root);
  exception
    when others =>
      begin
        Guiyom.Menus.Snapshots.clear (snapshot);
      exception
        when others =>
          null;
      end;
      Guiyom.Menus.destroy (root);
      raise;
  end test_snapshot_label_bound;

  procedure test_snapshot_direct_child_bound
    (reporter : in out Clair.Test.Reporter.Context)
  is
    snapshot : Guiyom.Menus.Snapshots.Snapshot;
    root : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    rejected : Boolean := False;

    procedure append_separators
      (model : not null Guiyom.Menus.Menu_Model_Access;
       count : Natural) is
    begin
      for index in 1 .. count loop
        pragma Unreferenced (index);
        Guiyom.Menus.append_separator (model.all);
      end loop;
    end append_separators;
  begin
    append_separators
      (root, Guiyom.Menus.Snapshots.MAX_DIRECT_CHILDREN);
    Guiyom.Menus.Snapshots.capture (snapshot, root);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Menus.Snapshots.length (snapshot) =
         Guiyom.Menus.Snapshots.MAX_DIRECT_CHILDREN and then
       Guiyom.Menus.Snapshots.direct_child_count (snapshot, 0) =
         Guiyom.Menus.Snapshots.MAX_DIRECT_CHILDREN and then
       Guiyom.Menus.Snapshots.direct_child_position_at
         (snapshot, 0, Guiyom.Menus.Snapshots.MAX_DIRECT_CHILDREN) =
           Guiyom.Menus.Snapshots.MAX_DIRECT_CHILDREN,
       "Snapshot capture must admit the exact direct-child safety bound and index its last child.");

    Guiyom.Menus.Snapshots.clear (snapshot);
    Guiyom.Menus.destroy (root);
    root := Guiyom.Menus.create;
    append_separators
      (root, Guiyom.Menus.Snapshots.MAX_DIRECT_CHILDREN + 1);

    begin
      Guiyom.Menus.Snapshots.capture (snapshot, root);
    exception
      when Constraint_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then Guiyom.Menus.Snapshots.is_empty (snapshot),
       "One-past direct-child count must be rejected transactionally.");

    Guiyom.Menus.destroy (root);
  exception
    when others =>
      begin
        Guiyom.Menus.Snapshots.clear (snapshot);
      exception
        when others =>
          null;
      end;
      Guiyom.Menus.destroy (root);
      raise;
  end test_snapshot_direct_child_bound;

  procedure test_snapshot_total_item_bound
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ROOT_COUNT : constant Positive := 4;
    FULL_CHILDREN : constant Positive :=
      Guiyom.Menus.Snapshots.MAX_DIRECT_CHILDREN;
    LAST_AT_MAX : constant Positive :=
      Guiyom.Menus.Snapshots.MAX_ITEMS -
      (ROOT_COUNT - 1) * FULL_CHILDREN -
      ROOT_COUNT;

    snapshot : Guiyom.Menus.Snapshots.Snapshot;
    root : Guiyom.Menus.Menu_Model_Access := null;
    rejected : Boolean := False;

    function build_topology
      (last_child_count : Positive) return Guiyom.Menus.Menu_Model_Access
    is
      result : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
      child  : Guiyom.Menus.Menu_Model_Access := null;
      child_count : Positive;
    begin
      for ordinal in 1 .. ROOT_COUNT loop
        child := Guiyom.Menus.create;
        child_count :=
          (if ordinal = ROOT_COUNT then last_child_count else FULL_CHILDREN);
        for item in 1 .. child_count loop
          pragma Unreferenced (item);
          Guiyom.Menus.append_separator (child.all);
        end loop;
        Guiyom.Menus.append_submenu
          (result.all, "Root" & Positive'image (ordinal), child);
        child := null;
      end loop;
      return result;
    exception
      when others =>
        Guiyom.Menus.destroy (child);
        Guiyom.Menus.destroy (result);
        raise;
    end build_topology;
  begin
    root := build_topology (LAST_AT_MAX);
    Guiyom.Menus.Snapshots.capture (snapshot, root);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Menus.Snapshots.length (snapshot) =
         Guiyom.Menus.Snapshots.MAX_ITEMS and then
       Guiyom.Menus.Snapshots.direct_child_count (snapshot, ROOT_COUNT) =
         LAST_AT_MAX,
       "Snapshot capture must admit the exact total-item safety bound with indexed child ranges.");

    Guiyom.Menus.Snapshots.clear (snapshot);
    Guiyom.Menus.destroy (root);
    root := build_topology (LAST_AT_MAX + 1);

    begin
      Guiyom.Menus.Snapshots.capture (snapshot, root);
    exception
      when Constraint_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then Guiyom.Menus.Snapshots.is_empty (snapshot),
       "One-past total Snapshot item count must be rejected transactionally.");

    Guiyom.Menus.destroy (root);
  exception
    when others =>
      begin
        Guiyom.Menus.Snapshots.clear (snapshot);
      exception
        when others =>
          null;
      end;
      Guiyom.Menus.destroy (root);
      raise;
  end test_snapshot_total_item_bound;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu snapshot outlives source tree",
       test_snapshot_outlives_menu'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu snapshot subtree copy remaps and owns Actions",
       test_subtree_copy_remaps_and_owns_actions'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu snapshot callback hold survives reentrant clear",
       test_reentrant_snapshot_clear'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu snapshot failure rolls back acquired Action holds",
       test_capture_failure_releases_acquired_holds'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu snapshot nesting bound is transactional",
       test_snapshot_depth_bound'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu snapshot label bound is transactional",
       test_snapshot_label_bound'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu snapshot direct-child bound is transactional",
       test_snapshot_direct_child_bound'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu snapshot total-item bound is transactional",
       test_snapshot_total_item_bound'access);
  end run;

end Tests.Menu_Snapshots;

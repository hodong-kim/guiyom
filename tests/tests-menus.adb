-- ============================================================================
-- tests-menus.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom.Actions;
with Guiyom.Menus;
with System;
with System.Address_To_Access_Conversions;

package body Tests.Menus is

  use type Guiyom.Actions.Action_Access;
  use type Guiyom.Menus.Menu_Model_Access;

  type Destroy_State is record
    count : Natural := 0;
  end record;

  package State_Conversions is new System.Address_To_Access_Conversions
    (Destroy_State);

  procedure on_action_destroy (user_data : System.Address)
  is
    state : constant State_Conversions.Object_Pointer :=
      State_Conversions.to_pointer (user_data);
  begin
    state.count := state.count + 1;
  end on_action_destroy;

  function to_address (value : access Destroy_State) return System.Address is
  begin
    return State_Conversions.to_address
      (State_Conversions.Object_Pointer (value));
  end to_address;

  procedure test_menu_releases_transferred_action_references
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state  : aliased Destroy_State;
    model  : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create
        ("shared", null, to_address (state'unchecked_access),
         on_action_destroy'access);
  begin
    -- Two menu entries consume two distinct strong references to the same Action.
    Guiyom.Actions.retain (action.all);
    Guiyom.Menus.append_item (model.all, "First", action);
    Guiyom.Menus.append_item (model.all, "Second", action);
    action := null;

    Guiyom.Menus.destroy (model);
    Clair.Test.Assertions.assert_true
      (reporter, model = null and then state.count = 1,
       "Menu teardown must release every transferred Action reference exactly once.");
  exception
    when others =>
      if model /= null then
        Guiyom.Menus.destroy (model);
      end if;
      if action /= null then
        Guiyom.Actions.release (action);
      end if;
      raise;
  end test_menu_releases_transferred_action_references;

  procedure test_action_item_accepts_inert_null
    (reporter : in out Clair.Test.Reporter.Context)
  is
    model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
  begin
    Guiyom.Menus.append_item (model.all, "inert", null);
    declare
      items : constant Guiyom.Menus.Item_Vectors.Vector := Guiyom.Menus.get_items (model.all);
    begin
      Clair.Test.Assertions.assert_equal_boolean
        (reporter,
         not items.is_empty and then items.first_element.action = null,
         True,
         "Null Action menu items must remain valid inert presentation entries.");
    end;
    Guiyom.Menus.destroy (model);
  exception
    when others =>
      if model /= null then
        Guiyom.Menus.destroy (model);
      end if;
      raise;
  end test_action_item_accepts_inert_null;

  procedure test_submenu_tree_rejects_invalid_ownership
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root       : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    child      : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    grandchild : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    duplicate_rejected : Boolean := False;
    cycle_rejected     : Boolean := False;
  begin
    Guiyom.Menus.append_submenu (root.all, "Child", child);
    Guiyom.Menus.append_submenu (child.all, "Grandchild", grandchild);

    begin
      Guiyom.Menus.append_submenu (root.all, "Duplicate", child);
    exception
      when Program_Error =>
        duplicate_rejected := True;
    end;

    begin
      Guiyom.Menus.append_submenu (grandchild.all, "Cycle", root);
    exception
      when Program_Error =>
        cycle_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter, duplicate_rejected and then cycle_rejected,
       "Menu topology must reject shared-child ownership and ancestor cycles.");

    Guiyom.Menus.destroy (root);
    child := null;
    grandchild := null;
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, root = null, True,
       "Destroying a Menu root must consume the complete owned submenu tree.");
  exception
    when others =>
      if root /= null then
        Guiyom.Menus.destroy (root);
        child := null;
        grandchild := null;
      else
        if child /= null then
          Guiyom.Menus.destroy (child);
          grandchild := null;
        end if;
        if grandchild /= null then
          Guiyom.Menus.destroy (grandchild);
        end if;
      end if;
      raise;
  end test_submenu_tree_rejects_invalid_ownership;

  procedure test_deep_tree_teardown_is_iterative
    (reporter : in out Clair.Test.Reporter.Context)
  is
    DEPTH : constant Positive := 4_096;
    root  : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    cursor : Guiyom.Menus.Menu_Model_Access := root;
  begin
    for i in 1 .. DEPTH loop
      declare
        child : constant Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
      begin
        Guiyom.Menus.append_submenu (cursor.all, "Level" & i'image, child);
        cursor := child;
      end;
    end loop;

    Guiyom.Menus.destroy (root);
    cursor := null;
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, root = null, True,
       "Deep Menu teardown must not depend on recursive call-stack depth.");
  exception
    when others =>
      if root /= null then
        Guiyom.Menus.destroy (root);
      end if;
      cursor := null;
      raise;
  end test_deep_tree_teardown_is_iterative;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menus release transferred Action references",
       test_menu_releases_transferred_action_references'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu Action item accepts inert null ownership",
       test_action_item_accepts_inert_null'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu ownership is a cycle-free single-parent tree",
       test_submenu_tree_rejects_invalid_ownership'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Deep Menu teardown is iterative",
       test_deep_tree_teardown_is_iterative'access);
  end run;

end Tests.Menus;

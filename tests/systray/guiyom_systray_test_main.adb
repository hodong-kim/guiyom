-- ============================================================================
-- guiyom_systray_test_main.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Event_Loop;
with Clair.Status;
with Guiyom.Actions;
with Guiyom.Menus;
with Guiyom.Menus.Snapshots;
with Guiyom.Menus.Tester;
with Guiyom.Systray;
with Guiyom.Systray.Tester;
with System;
with System.Address_To_Access_Conversions;

procedure Guiyom_Systray_Test_Main is

  use type Clair.Status.Code;
  use type Guiyom.Actions.Action_Access;
  use type Guiyom.Menus.Menu_Model_Access;

  type Context_Access is access all Guiyom.Systray.Context;

  type Callback_State is record
    context          : Context_Access := null;
    replacement      : Guiyom.Menus.Menu_Model_Access := null;
    execution_count  : Natural := 0;
    destroy_count    : Natural := 0;
    replacement_status : Clair.Status.Code := Clair.Status.INTERNAL_ERROR;
  end record;

  package State_Conversions is new System.Address_To_Access_Conversions
    (Callback_State);

  function to_address (value : access Callback_State) return System.Address is
  begin
    return State_Conversions.to_address
      (State_Conversions.Object_Pointer (value));
  end to_address;

  procedure require
    (condition : Boolean;
     message   : String) is
  begin
    if not condition then
      raise Program_Error with message;
    end if;
  end require;

  procedure require_ok
    (status  : Clair.Status.Code;
     message : String) is
  begin
    require (status = Clair.Status.OK, message);
  end require_ok;

  procedure on_replacing_action (user_data : System.Address)
  is
    state : constant State_Conversions.Object_Pointer :=
      State_Conversions.to_pointer (user_data);
  begin
    state.execution_count := state.execution_count + 1;
    state.replacement_status := Guiyom.Systray.set_menu
      (state.context.all, state.replacement);
  end on_replacing_action;

  procedure on_counting_action (user_data : System.Address)
  is
    state : constant State_Conversions.Object_Pointer :=
      State_Conversions.to_pointer (user_data);
  begin
    state.execution_count := state.execution_count + 1;
  end on_counting_action;

  procedure on_destroy (user_data : System.Address)
  is
    state : constant State_Conversions.Object_Pointer :=
      State_Conversions.to_pointer (user_data);
  begin
    state.destroy_count := state.destroy_count + 1;
  end on_destroy;

  procedure test_reentrant_menu_replacement is
    event_loop : aliased Clair.Event_Loop.Context;
    tray       : aliased Guiyom.Systray.Context;
    state      : aliased Callback_State;
    original   : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    replacement : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action     : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create
        ("replace", on_replacing_action'unrestricted_access,
         to_address (state'unchecked_access), on_destroy'unrestricted_access);
    replacement_action : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create ("replacement", null);
    loop_ready : Boolean := False;
    tray_ready : Boolean := False;
  begin
    require_ok
      (Clair.Event_Loop.initialize (event_loop),
       "adapter test Event Loop initialization failed");
    loop_ready := True;

    require_ok
      (Guiyom.Systray.initialize
         (tray, event_loop'unchecked_access),
       "menu-only adapter initialization failed");
    tray_ready := True;

    Guiyom.Menus.append_item (original.all, "Replace", action);
    action := null;
    Guiyom.Menus.append_item (replacement.all, "Replacement", replacement_action);
    replacement_action := null;

    require_ok
      (Guiyom.Systray.set_menu (tray, original),
       "initial adapter menu publication failed");
    Guiyom.Menus.destroy (original);

    state.context     := tray'unchecked_access;
    state.replacement := replacement;
    require_ok
      (Guiyom.Systray.Tester.dispatch_action_for_test (tray, 1),
       "adapter action dispatch failed");

    require
      (state.execution_count = 1 and then
       state.replacement_status = Clair.Status.OK and then
       state.destroy_count = 1 and then
       Guiyom.Systray.Tester.current_menu_length_for_test (tray) = 1,
       "reentrant menu replacement did not preserve callback-duration Action lifetime");

    state.context     := null;
    state.replacement := null;
    Guiyom.Menus.destroy (replacement);

    require_ok
      (Guiyom.Systray.finalize (tray),
       "adapter finalization failed after reentrant replacement");
    tray_ready := False;
    require_ok
      (Clair.Event_Loop.finalize (event_loop),
       "adapter test Event Loop finalization failed");
    loop_ready := False;
  exception
    when others =>
      state.context := null;
      state.replacement := null;
      if original /= null then
        Guiyom.Menus.destroy (original);
      end if;
      if replacement /= null then
        Guiyom.Menus.destroy (replacement);
      end if;
      if action /= null then
        Guiyom.Actions.release (action);
      end if;
      if replacement_action /= null then
        Guiyom.Actions.release (replacement_action);
      end if;
      if tray_ready then
        declare
          ignored : constant Clair.Status.Code := Guiyom.Systray.finalize (tray);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      end if;
      if loop_ready then
        declare
          ignored : constant Clair.Status.Code :=
            Clair.Event_Loop.finalize (event_loop);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      end if;
      raise;
  end test_reentrant_menu_replacement;

  procedure test_activation_action_lifetime is
    event_loop : aliased Clair.Event_Loop.Context;
    tray       : aliased Guiyom.Systray.Context;
    state      : aliased Callback_State;
    activation : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create
        ("activate", on_counting_action'unrestricted_access,
         to_address (state'unchecked_access), on_destroy'unrestricted_access);
    loop_ready : Boolean := False;
    tray_ready : Boolean := False;
  begin
    require_ok
      (Clair.Event_Loop.initialize (event_loop),
       "activation test Event Loop initialization failed");
    loop_ready := True;

    require_ok
      (Guiyom.Systray.initialize
         (tray, event_loop'unchecked_access, activation),
       "activation-enabled adapter initialization failed");
    tray_ready := True;
    Guiyom.Actions.release (activation);

    require_ok
      (Guiyom.Systray.Tester.dispatch_activation_for_test (tray),
       "adapter activation dispatch failed");
    require
      (state.execution_count = 1 and then state.destroy_count = 0,
       "adapter activation must retain its Action independently of caller ownership");

    require_ok
      (Guiyom.Systray.finalize (tray),
       "activation-enabled adapter finalization failed");
    tray_ready := False;
    require
      (state.destroy_count = 1,
       "adapter finalization must release the retained activation Action");

    require_ok
      (Clair.Event_Loop.finalize (event_loop),
       "activation test Event Loop finalization failed");
    loop_ready := False;
  exception
    when others =>
      if activation /= null then
        Guiyom.Actions.release (activation);
      end if;
      if tray_ready then
        declare
          ignored : constant Clair.Status.Code := Guiyom.Systray.finalize (tray);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      end if;
      if loop_ready then
        declare
          ignored : constant Clair.Status.Code :=
            Clair.Event_Loop.finalize (event_loop);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      end if;
      raise;
  end test_activation_action_lifetime;

  procedure test_failed_candidate_preserves_current_binding is
    event_loop : aliased Clair.Event_Loop.Context;
    tray       : aliased Guiyom.Systray.Context;
    current_state : aliased Callback_State;
    candidate_state : aliased Callback_State;
    current_model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    candidate_model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    malformed_child : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    current_action : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create
        ("current", on_counting_action'unrestricted_access,
         to_address (current_state'unchecked_access),
         on_destroy'unrestricted_access);
    candidate_action : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create
        ("candidate", null,
         to_address (candidate_state'unchecked_access),
         on_destroy'unrestricted_access);
    rejected   : Boolean := False;
    loop_ready : Boolean := False;
    tray_ready : Boolean := False;
  begin
    Guiyom.Menus.append_item (current_model.all, "Current", current_action);
    current_action := null;
    Guiyom.Menus.append_item (candidate_model.all, "Candidate", candidate_action);
    candidate_action := null;
    Guiyom.Menus.append_submenu (candidate_model.all, "Malformed", malformed_child);
    Guiyom.Menus.Tester.clear_parent_for_test (malformed_child);

    require_ok
      (Clair.Event_Loop.initialize (event_loop),
       "rollback test Event Loop initialization failed");
    loop_ready := True;
    require_ok
      (Guiyom.Systray.initialize (tray, event_loop'unchecked_access),
       "rollback test adapter initialization failed");
    tray_ready := True;

    require_ok
      (Guiyom.Systray.set_menu (tray, current_model),
       "rollback test initial menu publication failed");
    Guiyom.Menus.destroy (current_model);

    begin
      declare
        ignored : constant Clair.Status.Code :=
          Guiyom.Systray.set_menu (tray, candidate_model);
        pragma Unreferenced (ignored);
      begin
        null;
      end;
    exception
      when Program_Error =>
        rejected := True;
    end;

    require
      (rejected and then candidate_state.destroy_count = 0 and then
       Guiyom.Systray.Tester.current_menu_length_for_test (tray) = 1,
       "failed candidate capture must preserve old binding and roll back candidate holds");

    require_ok
      (Guiyom.Systray.Tester.dispatch_action_for_test (tray, 1),
       "old binding was not dispatchable after candidate rollback");
    require
      (current_state.execution_count = 1 and then current_state.destroy_count = 0,
       "candidate failure must not retire current Action ownership");

    Guiyom.Menus.destroy (candidate_model);
    malformed_child := null;
    require
      (candidate_state.destroy_count = 1,
       "failed candidate source must retain exactly its original Action ownership");

    require_ok
      (Guiyom.Systray.finalize (tray),
       "rollback test adapter finalization failed");
    tray_ready := False;
    require
      (current_state.destroy_count = 1,
       "adapter finalization must retire the preserved current binding");

    require_ok
      (Clair.Event_Loop.finalize (event_loop),
       "rollback test Event Loop finalization failed");
    loop_ready := False;
  exception
    when others =>
      if current_model /= null then
        Guiyom.Menus.destroy (current_model);
      end if;
      if candidate_model /= null then
        Guiyom.Menus.destroy (candidate_model);
        malformed_child := null;
      end if;
      if malformed_child /= null then
        Guiyom.Menus.destroy (malformed_child);
      end if;
      if current_action /= null then
        Guiyom.Actions.release (current_action);
      end if;
      if candidate_action /= null then
        Guiyom.Actions.release (candidate_action);
      end if;
      if tray_ready then
        declare
          ignored : constant Clair.Status.Code := Guiyom.Systray.finalize (tray);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      end if;
      if loop_ready then
        declare
          ignored : constant Clair.Status.Code :=
            Clair.Event_Loop.finalize (event_loop);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      end if;
      raise;
  end test_failed_candidate_preserves_current_binding;

  procedure test_inert_null_action_item is
    event_loop : aliased Clair.Event_Loop.Context;
    tray       : aliased Guiyom.Systray.Context;
    model      : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    loop_ready : Boolean := False;
    tray_ready : Boolean := False;
  begin
    Guiyom.Menus.append_item (model.all, "Disabled", null);

    require_ok
      (Clair.Event_Loop.initialize (event_loop),
       "inert-item Event Loop initialization failed");
    loop_ready := True;
    require_ok
      (Guiyom.Systray.initialize (tray, event_loop'unchecked_access),
       "inert-item adapter initialization failed");
    tray_ready := True;

    require_ok
      (Guiyom.Systray.set_menu (tray, model),
       "inert null Action item must publish as disabled presentation");
    require
      (Guiyom.Systray.Tester.current_menu_length_for_test (tray) = 1,
       "inert null Action item was lost during adapter conversion");
    require
      (Guiyom.Systray.Tester.dispatch_action_for_test (tray, 1) =
         Clair.Status.CONTRACT_VIOLATION,
       "direct callback bypass for an inert null Action must fail closed");

    Guiyom.Menus.destroy (model);
    require_ok
      (Guiyom.Systray.finalize (tray),
       "inert-item adapter finalization failed");
    tray_ready := False;
    require_ok
      (Clair.Event_Loop.finalize (event_loop),
       "inert-item Event Loop finalization failed");
    loop_ready := False;
  exception
    when others =>
      if model /= null then
        Guiyom.Menus.destroy (model);
      end if;
      if tray_ready then
        declare
          ignored : constant Clair.Status.Code := Guiyom.Systray.finalize (tray);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      end if;
      if loop_ready then
        declare
          ignored : constant Clair.Status.Code :=
            Clair.Event_Loop.finalize (event_loop);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      end if;
      raise;
  end test_inert_null_action_item;

  procedure test_deep_menu_conversion is
    DEPTH      : constant Positive :=
      Guiyom.Menus.Snapshots.MAX_NESTING_DEPTH;
    event_loop : aliased Clair.Event_Loop.Context;
    tray       : aliased Guiyom.Systray.Context;
    root       : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    cursor     : Guiyom.Menus.Menu_Model_Access := root;
    leaf       : Guiyom.Actions.Action_Access := Guiyom.Actions.create ("leaf", null);
    loop_ready : Boolean := False;
    tray_ready : Boolean := False;
  begin
    for i in 1 .. DEPTH loop
      declare
        child : constant Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
      begin
        Guiyom.Menus.append_submenu (cursor.all, "Level" & i'image, child);
        cursor := child;
      end;
    end loop;
    Guiyom.Menus.append_item (cursor.all, "Leaf", leaf);
    leaf := null;

    require_ok
      (Clair.Event_Loop.initialize (event_loop),
       "deep conversion Event Loop initialization failed");
    loop_ready := True;
    require_ok
      (Guiyom.Systray.initialize (tray, event_loop'unchecked_access),
       "deep conversion adapter initialization failed");
    tray_ready := True;

    require_ok
      (Guiyom.Systray.set_menu (tray, root),
       "maximum-depth menu conversion failed");
    require
      (Guiyom.Systray.Tester.current_menu_length_for_test (tray) = DEPTH + 1,
       "deep adapter menu snapshot lost items");

    Guiyom.Menus.destroy (root);
    cursor := null;
    require_ok
      (Guiyom.Systray.finalize (tray),
       "deep conversion adapter finalization failed");
    tray_ready := False;
    require_ok
      (Clair.Event_Loop.finalize (event_loop),
       "deep conversion Event Loop finalization failed");
    loop_ready := False;
  exception
    when others =>
      if root /= null then
        Guiyom.Menus.destroy (root);
      end if;
      cursor := null;
      if leaf /= null then
        Guiyom.Actions.release (leaf);
      end if;
      if tray_ready then
        declare
          ignored : constant Clair.Status.Code := Guiyom.Systray.finalize (tray);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      end if;
      if loop_ready then
        declare
          ignored : constant Clair.Status.Code :=
            Clair.Event_Loop.finalize (event_loop);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      end if;
      raise;
  end test_deep_menu_conversion;

begin
  test_reentrant_menu_replacement;
  test_activation_action_lifetime;
  test_failed_candidate_preserves_current_binding;
  test_inert_null_action_item;
  test_deep_menu_conversion;
end Guiyom_Systray_Test_Main;

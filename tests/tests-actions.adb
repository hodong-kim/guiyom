-- ============================================================================
-- tests-actions.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom.Actions;
with System;
with System.Address_To_Access_Conversions;

package body Tests.Actions is

  use type Guiyom.Actions.Action_Access;

  type Callback_State is record
    execution_count : Natural := 0;
    destroy_count   : Natural := 0;
    release_during_callback : Guiyom.Actions.Action_Access := null;
  end record;

  package State_Conversions is new System.Address_To_Access_Conversions
    (Callback_State);

  function to_state (value : System.Address)
  return State_Conversions.Object_Pointer is
  begin
    return State_Conversions.to_pointer (value);
  end to_state;

  function to_address (value : access Callback_State) return System.Address is
  begin
    return State_Conversions.to_address
      (State_Conversions.Object_Pointer (value));
  end to_address;

  procedure on_execute (user_data : System.Address)
  is
    state : constant State_Conversions.Object_Pointer := to_state (user_data);
  begin
    state.execution_count := state.execution_count + 1;
    if state.release_during_callback /= null then
      Guiyom.Actions.release (state.release_during_callback);
    end if;
  end on_execute;

  procedure on_destroy (user_data : System.Address)
  is
    state : constant State_Conversions.Object_Pointer := to_state (user_data);
  begin
    state.destroy_count := state.destroy_count + 1;
  end on_destroy;

  procedure test_strong_reference_lifetime
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state  : aliased Callback_State;
    action : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create
        ("retained", on_execute'access, to_address (state'unchecked_access),
         on_destroy'access);
    held : Guiyom.Actions.Action_Access := action;
  begin
    Guiyom.Actions.retain (action.all);
    Guiyom.Actions.release (action);

    Clair.Test.Assertions.assert_true
      (reporter,
       action = null and then held /= null and then state.destroy_count = 0,
       "Releasing one Action reference must preserve another strong holder.");

    Guiyom.Actions.execute (held.all);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.execution_count = 1 and then state.destroy_count = 0,
       "A retained Action must remain executable after the original owner releases.");

    Guiyom.Actions.release (held);
    Clair.Test.Assertions.assert_true
      (reporter,
       held = null and then state.destroy_count = 1,
       "The final Action release must invoke destroy callback exactly once.");

    Guiyom.Actions.release (held);
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, state.destroy_count = 1, True,
       "Releasing a null Action reference must be idempotent.");
  end test_strong_reference_lifetime;

  procedure test_callback_reentrant_release
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state  : aliased Callback_State;
    action : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create
        ("reentrant", on_execute'access, to_address (state'unchecked_access),
         on_destroy'access);
    callback_hold : Guiyom.Actions.Action_Access := action;
  begin
    Guiyom.Actions.retain (action.all);
    state.release_during_callback := callback_hold;

    Guiyom.Actions.execute (action.all);
    callback_hold := state.release_during_callback;

    Clair.Test.Assertions.assert_true
      (reporter,
       state.execution_count = 1 and then
       state.release_during_callback = null and then
       callback_hold = null and then
       state.destroy_count = 0,
       "Action callbacks must run outside the Action lock and may release another strong holder.");

    Guiyom.Actions.release (action);
    Clair.Test.Assertions.assert_true
      (reporter, action = null and then state.destroy_count = 1,
       "The executing owner's final release must complete Action destruction.");
  exception
    when others =>
      if callback_hold /= null then
        Guiyom.Actions.release (callback_hold);
      end if;
      if state.release_during_callback /= null then
        Guiyom.Actions.release (state.release_during_callback);
      end if;
      if action /= null then
        Guiyom.Actions.release (action);
      end if;
      raise;
  end test_callback_reentrant_release;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Actions preserve strong-reference lifetime",
       test_strong_reference_lifetime'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Action callback permits reentrant reference release",
       test_callback_reentrant_release'access);
  end run;

end Tests.Actions;

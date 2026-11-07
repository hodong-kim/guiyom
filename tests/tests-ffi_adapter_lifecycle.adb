-- ============================================================================
-- tests-ffi_adapter_lifecycle.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Conversion;
with Interfaces.C;
with System;
with Guiyom.C;
with Guiyom.Widget_Address_Testing;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.C.Tester;
with Clair.Test.Assertions;

package body Tests.FFI_Adapter_Lifecycle is

  use type Guiyom.C.Adapter;
  use type Guiyom.C.Widget;
  use type Interfaces.C.int;

  function get_count (user_data : System.Address)
  return Interfaces.C.int
  with convention => c;

  function create_widget (user_data : System.Address)
  return Guiyom.C.Widget
  with convention => c;

  procedure bind_widget
    (widget    : Guiyom.C.Widget;
     index     : Interfaces.C.int;
     user_data : System.Address)
  with convention => c;

  type Callback_State is record
    count_result       : Interfaces.C.int := 0;
    get_count_calls    : Natural := 0;
    create_widget_calls : Natural := 0;
    bind_widget_calls  : Natural := 0;
    last_bound_index   : Interfaces.C.int := 0;
    saw_null_widget    : Boolean := False;
    return_null_widget : Boolean := False;
  end record;

  type Callback_State_Access is access all Callback_State;

  function to_callback_state is new Ada.Unchecked_Conversion
    (System.Address, Callback_State_Access);

  function state_get_count (user_data : System.Address)
  return Interfaces.C.int
  with convention => c;

  function state_create_widget (user_data : System.Address)
  return Guiyom.C.Widget
  with convention => c;

  procedure state_bind_widget
    (widget    : Guiyom.C.Widget;
     index     : Interfaces.C.int;
     user_data : System.Address)
  with convention => c;

  function get_count (user_data : System.Address) return Interfaces.C.int
  is
    pragma unreferenced (user_data);
  begin
    return 0;
  end get_count;

  function create_widget (user_data : System.Address) return Guiyom.C.Widget
  is
    pragma unreferenced (user_data);
  begin
    return Guiyom.C.Widget(System.NULL_ADDRESS);
  end create_widget;

  procedure bind_widget
    (widget    : Guiyom.C.Widget;
     index     : Interfaces.C.int;
     user_data : System.Address)
  is
    pragma unreferenced (widget, index, user_data);
  begin
    null;
  end bind_widget;

  function state_get_count (user_data : System.Address)
  return Interfaces.C.int
  is
    state : constant Callback_State_Access := to_callback_state (user_data);
  begin
    if state = null then
      raise Program_Error with "missing adapter callback state";
    end if;

    state.get_count_calls := state.get_count_calls + 1;
    return state.count_result;
  end state_get_count;

  function state_create_widget (user_data : System.Address)
  return Guiyom.C.Widget
  is
    state : constant Callback_State_Access := to_callback_state (user_data);
    row   : Guiyom.Widget.Button.Button_Access;
  begin
    if state = null then
      raise Program_Error with "missing adapter callback state";
    end if;

    state.create_widget_calls := state.create_widget_calls + 1;
    if state.return_null_widget then
      return Guiyom.C.NULL_WIDGET;
    end if;

    row := Guiyom.Widget.Button.create ("row");
    return Guiyom.C.Widget
      (Guiyom.Widget_Address_Testing.to_address
         (Guiyom.Widget.Widget_Access(row)));
  end state_create_widget;

  procedure state_bind_widget
    (widget    : Guiyom.C.Widget;
     index     : Interfaces.C.int;
     user_data : System.Address)
  is
    state : constant Callback_State_Access := to_callback_state (user_data);
  begin
    if state = null then
      raise Program_Error with "missing adapter callback state";
    end if;

    state.bind_widget_calls := state.bind_widget_calls + 1;
    state.last_bound_index  := index;
    state.saw_null_widget   := widget = Guiyom.C.NULL_WIDGET;
  end state_bind_widget;

  procedure release_adapter_refs
    (adapter          : Guiyom.C.Adapter;
     outstanding_refs : in out Natural) is
  begin
    while outstanding_refs > 0 loop
      Guiyom.C.adapter_unref (adapter);
      outstanding_refs := outstanding_refs - 1;
    end loop;
  end release_adapter_refs;

  procedure test_create_unref (reporter : in out Clair.Test.Reporter.Context)
  is
    adapter          : Guiyom.C.Adapter;
    outstanding_refs : Natural := 0;
  begin
    Guiyom.C.Tester.reset_adapter_lifecycle_counters;

    adapter := Guiyom.C.list_view_adapter_create
      (get_count'access,
       create_widget'access,
       bind_widget'access,
       System.NULL_ADDRESS);
    outstanding_refs := 1;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.C.Tester.live_adapter_count,
       1,
       "FFI adapter create must produce one live adapter.");

    release_adapter_refs (adapter, outstanding_refs);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.C.Tester.live_adapter_count,
       0,
       "Final unref must free the FFI adapter.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.C.Tester.created_adapter_count,
       1,
       "FFI adapter create counter must be 1.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.C.Tester.released_adapter_count,
       1,
       "Single unref must record one release.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.C.Tester.freed_adapter_count,
       1,
       "Single unref must record one free.");
  exception
    when others =>
      release_adapter_refs (adapter, outstanding_refs);
      raise;
  end test_create_unref;

  procedure test_ref_unref_balance
    (reporter : in out Clair.Test.Reporter.Context)
  is
    adapter          : Guiyom.C.Adapter;
    outstanding_refs : Natural := 0;
  begin
    Guiyom.C.Tester.reset_adapter_lifecycle_counters;

    adapter := Guiyom.C.list_view_adapter_create
      (get_count'access,
       create_widget'access,
       bind_widget'access,
       System.NULL_ADDRESS);
    outstanding_refs := 1;

    adapter          := Guiyom.C.adapter_ref (adapter);
    outstanding_refs := outstanding_refs + 1;

    Guiyom.C.adapter_unref (adapter);
    outstanding_refs := outstanding_refs - 1;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.C.Tester.live_adapter_count,
       1,
       "Adapter must remain live while initial reference remains.");

    release_adapter_refs (adapter, outstanding_refs);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.C.Tester.live_adapter_count,
       0,
       "Balanced final unref must free adapter.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.C.Tester.retained_adapter_count,
       1,
       "Explicit ref must record one retain.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.C.Tester.released_adapter_count,
       2,
       "Two unrefs must record two releases.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.C.Tester.freed_adapter_count,
       1,
       "Adapter must be freed exactly once.");
  exception
    when others =>
      release_adapter_refs (adapter, outstanding_refs);
      raise;
  end test_ref_unref_balance;

  procedure test_list_view_foreign_integer_rejection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    adapter : Guiyom.C.Adapter := Guiyom.C.Adapter(System.NULL_ADDRESS);
    view    : Guiyom.C.Widget := Guiyom.C.NULL_WIDGET;
    outstanding_refs : Natural := 0;

    procedure cleanup is
    begin
      if view /= Guiyom.C.NULL_WIDGET then
        begin
          Guiyom.C.widget_destroy (view);
        exception
          when others =>
            null;
        end;
      end if;
      release_adapter_refs (adapter, outstanding_refs);
    end cleanup;
  begin
    begin
      Guiyom.C.Tester.reset_adapter_lifecycle_counters;

      adapter := Guiyom.C.list_view_adapter_create
        (get_count'access,
         create_widget'access,
         bind_widget'access,
         System.NULL_ADDRESS);
      outstanding_refs := 1;

      view := Guiyom.C.widget_list_view_create (adapter, 20);
      Clair.Test.Assertions.assert_true
        (reporter,
         view /= Guiyom.C.NULL_WIDGET,
         "C List_View fixture must create a Widget.");
      if view = Guiyom.C.NULL_WIDGET then
        cleanup;
        return;
      end if;

      release_adapter_refs (adapter, outstanding_refs);
      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         Guiyom.C.Tester.live_adapter_count,
         1,
         "List_View must retain the adapter after caller unref.");

      Guiyom.C.widget_list_view_set_selected_index (view, -1);
      Guiyom.C.widget_list_view_set_selected_index (view, 1);
      Clair.Test.Assertions.assert_equal_integer
        (reporter,
         Integer(Guiyom.C.widget_list_view_get_selected_index (view)),
         0,
         "C List_View setter must reject negative and out-of-range indices.");

      Guiyom.C.widget_list_view_items_changed (view, 0, 0, 0);
      Guiyom.C.widget_list_view_items_changed (view, 1, -1, 0);
      Guiyom.C.widget_list_view_items_changed (view, 1, 0, -1);
      Clair.Test.Assertions.assert_equal_integer
        (reporter,
         Integer(Guiyom.C.widget_list_view_get_selected_index (view)),
         0,
         "Malformed C splice scalars must be rejected before Ada conversion.");
    exception
      when others =>
        cleanup;
        raise;
    end;

    Guiyom.C.widget_destroy (view);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.C.Tester.live_adapter_count,
       0,
       "Destroying the List_View must release its retained adapter.");
  end test_list_view_foreign_integer_rejection;

  procedure test_callback_contracts
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state : aliased Callback_State :=
      (count_result => 2, others => <>);
    adapter : Guiyom.C.Adapter := Guiyom.C.Adapter(System.NULL_ADDRESS);
    view    : Guiyom.C.Widget := Guiyom.C.NULL_WIDGET;
    outstanding_refs : Natural := 0;
    negative_rejected : Boolean := False;
    null_row_rejected : Boolean := False;

    procedure cleanup is
    begin
      if view /= Guiyom.C.NULL_WIDGET then
        begin
          Guiyom.C.widget_destroy (view);
        exception
          when others => null;
        end;
        view := Guiyom.C.NULL_WIDGET;
      end if;
      release_adapter_refs (adapter, outstanding_refs);
      adapter := Guiyom.C.Adapter(System.NULL_ADDRESS);
    end cleanup;

    procedure create_view is
    begin
      adapter := Guiyom.C.list_view_adapter_create
        (state_get_count'access,
         state_create_widget'access,
         state_bind_widget'access,
         state'address);
      outstanding_refs := 1;
      if adapter = Guiyom.C.Adapter(System.NULL_ADDRESS) then
        raise Program_Error with "callback fixture could not create adapter";
      end if;

      view := Guiyom.C.widget_list_view_create (adapter, 20);
      if view = Guiyom.C.NULL_WIDGET then
        raise Program_Error with "callback fixture could not create List_View";
      end if;

      Guiyom.C.adapter_unref (adapter);
      outstanding_refs := 0;
    end create_view;
  begin
    Guiyom.C.Tester.reset_adapter_lifecycle_counters;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.C.list_view_adapter_create
         (null, state_create_widget'access, state_bind_widget'access,
          state'address) = Guiyom.C.Adapter(System.NULL_ADDRESS) and then
       Guiyom.C.list_view_adapter_create
         (state_get_count'access, null, state_bind_widget'access,
          state'address) = Guiyom.C.Adapter(System.NULL_ADDRESS) and then
       Guiyom.C.list_view_adapter_create
         (state_get_count'access, state_create_widget'access, null,
          state'address) = Guiyom.C.Adapter(System.NULL_ADDRESS) and then
       Guiyom.C.Tester.live_adapter_count = 0,
       "C List_View adapter construction must reject every missing callback.");

    create_view;
    declare
      widget : constant Guiyom.Widget.Widget_Access :=
        Guiyom.Widget_Address_Testing.to_widget (System.Address(view));
    begin
      widget.all.arrange ((x => 0, y => 0, width => 100, height => 40));
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       state.get_count_calls = 1 and then
       state.create_widget_calls = 2 and then
       state.bind_widget_calls = 2 and then
       state.last_bound_index = 2 and then
       not state.saw_null_widget and then
       Guiyom.C.Tester.live_adapter_count = 1,
       "Retained C adapter callbacks must preserve user_data and one-based binding after caller unref.");

    cleanup;
    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.C.Tester.live_adapter_count, 0,
       "Destroying the List_View must end the retained callback lifetime.");

    state := (count_result => -1, others => <>);
    create_view;
    begin
      Guiyom.C.widget_list_view_set_selected_index (view, 1);
    exception
      when Program_Error => negative_rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       negative_rejected and then state.get_count_calls = 1,
       "A negative C adapter item count must fail fast as a callback contract violation.");
    cleanup;

    state :=
      (count_result => 1, return_null_widget => True, others => <>);
    create_view;
    begin
      declare
        widget : constant Guiyom.Widget.Widget_Access :=
          Guiyom.Widget_Address_Testing.to_widget (System.Address(view));
      begin
        widget.all.arrange ((x => 0, y => 0, width => 100, height => 20));
      end;
    exception
      when Program_Error => null_row_rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       null_row_rejected and then state.create_widget_calls = 1 and then
       state.bind_widget_calls = 0,
       "A null C adapter row Widget must fail fast before binding or adoption.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_callback_contracts;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Create and unref",
       test_create_unref'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Ref/unref balance",
       test_ref_unref_balance'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "List_View rejects malformed foreign integer input",
       test_list_view_foreign_integer_rejection'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "C List_View callback ownership and value contracts",
       test_callback_contracts'access);

  end run;

end Tests.FFI_Adapter_Lifecycle;

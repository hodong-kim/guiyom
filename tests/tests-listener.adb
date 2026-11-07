-- ============================================================================
-- tests-listener.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Conversion;
with System;
with Guiyom.C;
with Guiyom.Events;
with Guiyom.Widget;
with Guiyom.Widget.Tester;
with Clair.Test.Assertions;
with Interfaces.C;

package body Tests.Listener is

  use type Interfaces.Unsigned_64;

  type Test_Widget is new Guiyom.Widget.Object with null record;

  protected type Counter is
    procedure increment;
    function value return Natural;
  private
    count : Natural := 0;
  end Counter;

  protected body Counter is
    procedure increment is
    begin
      count := count + 1;
    end increment;

    function value return Natural is
    begin
      return count;
    end value;
  end Counter;

  type Counter_Access is access all Counter;

  function to_counter_access is new Ada.Unchecked_Conversion
    (System.Address, Counter_Access);

  type Listener_State is record
    widget : access Test_Widget;
    event  : Guiyom.Events.Event_Type := Guiyom.Events.Mouse_Button_Press;
    id_a   : Guiyom.Widget.Listener_Id := Guiyom.Widget.NULL_LISTENER_ID;
    id_b   : Guiyom.Widget.Listener_Id := Guiyom.Widget.NULL_LISTENER_ID;
    count_a : Counter_Access := null;
    count_b : Counter_Access := null;
  end record;

  type Listener_State_Access is access all Listener_State;

  function to_listener_state_access is new Ada.Unchecked_Conversion
    (System.Address, Listener_State_Access);

  type Depth_State is record
    widget    : access Test_Widget;
    event     : Guiyom.Events.Event_Type := Guiyom.Events.Mouse_Button_Press;
    calls     : Natural := 0;
    limit_hit : Boolean := False;
  end record;

  type Depth_State_Access is access all Depth_State;

  function to_depth_state_access is new Ada.Unchecked_Conversion
    (System.Address, Depth_State_Access);

  function on_count
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean;

  function on_c_count
    (sender    : System.Address;
     ev        : System.Address;
     user_data : System.Address) return Interfaces.C.C_bool
    with convention => c;

  function on_c_consume
    (sender    : System.Address;
     ev        : System.Address;
     user_data : System.Address) return Interfaces.C.C_bool
    with convention => c;

  function on_self_remove
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean;

  function on_remove_b
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean;

  function on_add_b
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean;

  function on_recursive_dispatch
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean;

  function on_depth_bounded_recursive_dispatch
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean;

  function on_remove_b_and_readd
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean;

  function on_remove_add_same_dispatch
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean;

  function on_count
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma unreferenced (sender, ev);
    count : constant Counter_Access := to_counter_access (user_data);
  begin
    count.increment;
    return False;
  end on_count;

  function on_c_count
    (sender    : System.Address;
     ev        : System.Address;
     user_data : System.Address) return Interfaces.C.C_bool
  is
    pragma unreferenced (sender, ev);
    count : constant Counter_Access := to_counter_access (user_data);
  begin
    count.increment;
    return Interfaces.C.C_bool(False);
  end on_c_count;

  function on_c_consume
    (sender    : System.Address;
     ev        : System.Address;
     user_data : System.Address) return Interfaces.C.C_bool
  is
    pragma unreferenced (sender, ev);
    count : constant Counter_Access := to_counter_access (user_data);
  begin
    count.increment;
    return Interfaces.C.C_bool(True);
  end on_c_consume;

  function on_self_remove
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma unreferenced (sender, ev);
    state : constant Listener_State_Access :=
      to_listener_state_access (user_data);
  begin
    state.count_a.increment;
    state.widget.remove_listener (state.event, state.id_a);
    return False;
  end on_self_remove;

  function on_remove_b
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma unreferenced (sender, ev);
    state : constant Listener_State_Access :=
      to_listener_state_access (user_data);
  begin
    state.count_a.increment;
    state.widget.remove_listener (state.event, state.id_b);
    return False;
  end on_remove_b;

  function on_add_b
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma unreferenced (sender, ev);
    state : constant Listener_State_Access :=
      to_listener_state_access (user_data);
  begin
    state.count_a.increment;
    state.id_b := state.widget.add_listener
      (state.event, on_count'access, state.count_b.all'address);
    return False;
  end on_add_b;

  function on_recursive_dispatch
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma unreferenced (sender);
    state : constant Listener_State_Access :=
      to_listener_state_access (user_data);
  begin
    state.count_a.increment;

    if state.count_a.value = 1 then
      state.widget.remove_listener (state.event, state.id_b);
      state.widget.dispatch_event (state.event, ev);
    end if;

    return False;
  end on_recursive_dispatch;

  function on_depth_bounded_recursive_dispatch
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma unreferenced (sender);
    state : constant Depth_State_Access := to_depth_state_access (user_data);
  begin
    state.calls := state.calls + 1;

    begin
      state.widget.dispatch_event (state.event, ev);
    exception
      when Program_Error =>
        state.limit_hit := True;
    end;

    return False;
  end on_depth_bounded_recursive_dispatch;

  function on_remove_b_and_readd
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma unreferenced (sender, ev);
    state : constant Listener_State_Access :=
      to_listener_state_access (user_data);
  begin
    state.count_a.increment;

    if state.count_a.value = 1 then
      state.widget.remove_listener (state.event, state.id_b);
      state.id_b := state.widget.add_listener
        (state.event, on_count'access, state.count_b.all'address);
    end if;

    return False;
  end on_remove_b_and_readd;

  function on_remove_add_same_dispatch
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma unreferenced (sender, ev);
    state : constant Listener_State_Access :=
      to_listener_state_access (user_data);
  begin
    state.count_a.increment;
    state.widget.remove_listener (state.event, state.id_b);
    state.id_b := state.widget.add_listener
      (state.event, on_count'access, state.count_b.all'address);
    state.widget.remove_listener (state.event, state.id_b);
    return False;
  end on_remove_add_same_dispatch;

  procedure test_self_remove (reporter : in out Clair.Test.Reporter.Context)
  is
    widget : aliased Test_Widget;
    count  : aliased Counter;
    state  : aliased Listener_State :=
      (widget  => widget'unchecked_access,
       count_a => count'unchecked_access,
       others  => <>);
    ev : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
  begin
    state.id_a := widget.add_listener
      (state.event, on_self_remove'access, state'address);

    widget.dispatch_event (state.event, ev'access);
    widget.dispatch_event (state.event, ev'access);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       count.value,
       1,
       "self-removed listener must not run on later dispatch.");
  end test_self_remove;

  procedure test_mutual_remove (reporter : in out Clair.Test.Reporter.Context)
  is
    widget  : aliased Test_Widget;
    count_a : aliased Counter;
    count_b : aliased Counter;
    state   : aliased Listener_State :=
      (widget  => widget'unchecked_access,
       count_a => count_a'unchecked_access,
       count_b => count_b'unchecked_access,
       others  => <>);
    ev : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
  begin
    state.id_a := widget.add_listener
      (state.event, on_remove_b'access, state'address);
    state.id_b := widget.add_listener
      (state.event, on_count'access, count_b'address);

    widget.dispatch_event (state.event, ev'access);
    widget.dispatch_event (state.event, ev'access);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       count_a.value,
       2,
       "remover listener must remain active.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       count_b.value,
       0,
       "removed listener must not be called from stale snapshot.");
  end test_mutual_remove;

  procedure test_add_during_dispatch
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget  : aliased Test_Widget;
    count_a : aliased Counter;
    count_b : aliased Counter;
    state   : aliased Listener_State :=
      (widget  => widget'unchecked_access,
       count_a => count_a'unchecked_access,
       count_b => count_b'unchecked_access,
       others  => <>);
    ev : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
  begin
    state.id_a := widget.add_listener
      (state.event, on_add_b'access, state'address);

    widget.dispatch_event (state.event, ev'access);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       count_b.value,
       0,
       "listener added during dispatch must not run in same cycle.");

    widget.dispatch_event (state.event, ev'access);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       count_b.value,
       1,
       "listener added during dispatch must run on later cycle.");
  end test_add_during_dispatch;

  procedure test_stale_id_ignored
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget : aliased Test_Widget;
    count  : aliased Counter;
    stale  : Guiyom.Widget.Listener_Id;
    fresh  : Guiyom.Widget.Listener_Id;
    pragma unreferenced (fresh);
    ev : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
  begin
    stale := widget.add_listener
      (Guiyom.Events.Mouse_Button_Press, on_count'access, count'address);
    widget.remove_listener (Guiyom.Events.Mouse_Button_Press, stale);

    fresh := widget.add_listener
      (Guiyom.Events.Mouse_Button_Press, on_count'access, count'address);
    widget.remove_listener (Guiyom.Events.Mouse_Button_Press, stale);

    widget.dispatch_event (Guiyom.Events.Mouse_Button_Press, ev'access);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       count.value,
       1,
       "stale listener id must not remove a reused slot.");
  end test_stale_id_ignored;

  procedure test_recursive_dispatch
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget  : aliased Test_Widget;
    count_a : aliased Counter;
    count_b : aliased Counter;
    state   : aliased Listener_State :=
      (widget  => widget'unchecked_access,
       count_a => count_a'unchecked_access,
       count_b => count_b'unchecked_access,
       others  => <>);
    ev : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
  begin
    state.id_a := widget.add_listener
      (state.event, on_recursive_dispatch'access, state'address);
    state.id_b := widget.add_listener
      (state.event, on_count'access, count_b'address);

    widget.dispatch_event (state.event, ev'access);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       count_a.value,
       2,
       "recursive dispatch must be allowed and bounded by test guard.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       count_b.value,
       0,
       "recursive remove must prevent stale listener invocation.");
  end test_recursive_dispatch;

  procedure test_recursive_dispatch_depth_bound
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget : aliased Test_Widget;
    state  : aliased Depth_State :=
      (widget => widget'unchecked_access, others => <>);
    ordinary_count : aliased Counter;
    recursive_id : Guiyom.Widget.Listener_Id;
    ordinary_id  : Guiyom.Widget.Listener_Id;
    pragma unreferenced (ordinary_id);
    ev : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
    limit : constant Positive :=
      Guiyom.Widget.Tester.listener_dispatch_depth_limit_for_test;
  begin
    recursive_id := widget.add_listener
      (state.event, on_depth_bounded_recursive_dispatch'access, state'address);

    widget.dispatch_event (state.event, ev'access);

    Clair.Test.Assertions.assert_true
      (reporter,
       state.limit_hit and then state.calls = limit,
       "recursive listener dispatch must stop at the configured depth bound.");

    widget.remove_listener (state.event, recursive_id);
    ordinary_id := widget.add_listener
      (state.event, on_count'access, ordinary_count'address);
    widget.dispatch_event (state.event, ev'access);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       ordinary_count.value,
       1,
       "listener depth must unwind to zero after the recursion guard fires.");
  end test_recursive_dispatch_depth_bound;

  procedure test_remove_and_readd_during_dispatch
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget  : aliased Test_Widget;
    count_a : aliased Counter;
    count_b : aliased Counter;
    state   : aliased Listener_State :=
      (widget  => widget'unchecked_access,
       count_a => count_a'unchecked_access,
       count_b => count_b'unchecked_access,
       others  => <>);
    ev : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
  begin
    state.id_a := widget.add_listener
      (state.event, on_remove_b_and_readd'access, state'address);
    state.id_b := widget.add_listener
      (state.event, on_count'access, count_b'address);

    widget.dispatch_event (state.event, ev'access);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       count_b.value,
       0,
       "removed snapshot listener must not run even if slot is reused.");

    widget.dispatch_event (state.event, ev'access);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       count_b.value,
       1,
       "readded listener must run only on a later dispatch.");
  end test_remove_and_readd_during_dispatch;

  procedure test_remove_add_remove_same_dispatch
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget  : aliased Test_Widget;
    count_a : aliased Counter;
    count_b : aliased Counter;
    state   : aliased Listener_State :=
      (widget  => widget'unchecked_access,
       count_a => count_a'unchecked_access,
       count_b => count_b'unchecked_access,
       others  => <>);
    ev : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
  begin
    state.id_a := widget.add_listener
      (state.event, on_remove_add_same_dispatch'access, state'address);
    state.id_b := widget.add_listener
      (state.event, on_count'access, count_b'address);

    widget.dispatch_event (state.event, ev'access);
    widget.dispatch_event (state.event, ev'access);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       count_a.value,
       2,
       "mutating listener must remain stable across dispatch cycles.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       count_b.value,
       0,
       "same-dispatch add/remove listener must never be invoked.");
  end test_remove_add_remove_same_dispatch;

  procedure test_c_listener_invoker_path
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget : aliased Test_Widget;
    count  : aliased Counter;
    id     : Guiyom.Widget.Listener_Id;
    ev     : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
  begin
    id := widget.add_c_listener
      (Guiyom.Events.Mouse_Button_Press,
       on_c_count'access,
       count'address);

    widget.dispatch_event (Guiyom.Events.Mouse_Button_Press, ev'access);
    widget.remove_listener (Guiyom.Events.Mouse_Button_Press, id);
    widget.dispatch_event (Guiyom.Events.Mouse_Button_Press, ev'access);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       count.value,
       1,
       "C listener invoker path must call once and respect removal.");
  end test_c_listener_invoker_path;

  procedure test_c_listener_consumes_dispatch
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget    : aliased Test_Widget;
    first     : aliased Counter;
    second    : aliased Counter;
    first_id  : Guiyom.Widget.Listener_Id;
    second_id : Guiyom.Widget.Listener_Id;
    ev        : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
  begin
    first_id := widget.add_c_listener
      (Guiyom.Events.Mouse_Button_Press,
       on_c_consume'access,
       first'address);
    second_id := widget.add_c_listener
      (Guiyom.Events.Mouse_Button_Press,
       on_c_count'access,
       second'address);
    pragma unreferenced (first_id, second_id);

    widget.dispatch_event (Guiyom.Events.Mouse_Button_Press, ev'access);

    Clair.Test.Assertions.assert_true
      (reporter,
       first.value = 1 and then second.value = 0,
       "A true C listener result must consume the event before later listeners.");
  end test_c_listener_consumes_dispatch;

  procedure test_c_listener_public_registration_boundary
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget : aliased Test_Widget;
    count  : aliased Counter;
    handle : constant Guiyom.C.Widget := Guiyom.C.Widget(widget'address);
    event_value : constant Guiyom.C.C_Event_Type :=
      Guiyom.C.C_EVENT_MOUSE_BUTTON_PRESS;
    invalid_event_value : constant Guiyom.C.C_Event_Type := 21;
    id : Guiyom.C.Listener_Id;
    ev : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
  begin
    id := Guiyom.C.widget_add_listener
      (handle, event_value, on_c_count'access, count'address);

    Clair.Test.Assertions.assert_true
      (reporter,
       id /= 0 and then
       Guiyom.C.widget_add_listener
         (handle, event_value, null, count'address) = 0 and then
       Guiyom.C.widget_add_listener
         (handle, invalid_event_value, on_c_count'access, count'address) = 0,
       "C listener registration must reject missing callbacks and invalid event tags with ID 0.");

    Guiyom.C.widget_remove_listener (handle, invalid_event_value, id);
    widget.dispatch_event (Guiyom.Events.Mouse_Button_Press, ev'access);
    Guiyom.C.widget_remove_listener (handle, event_value, id);
    widget.dispatch_event (Guiyom.Events.Mouse_Button_Press, ev'access);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       count.value,
       1,
       "C listener registration must preserve exact user_data and valid removal semantics.");
  end test_c_listener_public_registration_boundary;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Self-remove during dispatch",
       test_self_remove'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Remove another listener during dispatch",
       test_mutual_remove'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Add listener during dispatch",
       test_add_during_dispatch'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Stale Listener_Id rejection",
       test_stale_id_ignored'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Recursive dispatch with deferred reclaim",
       test_recursive_dispatch'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Recursive dispatch depth is bounded",
       test_recursive_dispatch_depth_bound'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Remove and readd during dispatch",
       test_remove_and_readd_during_dispatch'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Remove/add/remove during dispatch",
       test_remove_add_remove_same_dispatch'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "C listener invoker path",
       test_c_listener_invoker_path'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "C listener true result consumes dispatch",
       test_c_listener_consumes_dispatch'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "C listener public registration boundary",
       test_c_listener_public_registration_boundary'access);

  end run;

end Tests.Listener;

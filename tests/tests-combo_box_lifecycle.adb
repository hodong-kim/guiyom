-- ============================================================================
-- tests-combo_box_lifecycle.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Clair.Test.Assertions;
with Guiyom.C;
with Guiyom.Events;
with Guiyom.Widget_Address_Testing;
with Guiyom.Widget;
with Guiyom.Widget.Combo_Box;
with Guiyom.Widget.Combo_Box.Tester;
with Guiyom.Widget.List_View;
with Guiyom.Widget.Tester;
with Interfaces.C;

package body Tests.Combo_Box_Lifecycle is

  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Widget.Combo_Box.Combo_Box_Access;
  use type Interfaces.C.int;

  TEST_TIMEOUT                 : constant Duration := 2.0;
  OWNER_SYNC_BLOCK_PROBE_DELAY : constant Duration := 0.05;

  type Adapter_Operation is
    (Count_Operation,
     Bind_Operation);

  type Adapter_Worker_Outcome is
    (Adapter_Pending,
     Adapter_Succeeded,
     Adapter_Program_Error,
     Adapter_Unexpected_Error);

  protected type Adapter_Worker_State is
    procedure mark_started;
    procedure mark_completed (outcome : Adapter_Worker_Outcome);
    entry wait_started;
    entry wait_completed (outcome : out Adapter_Worker_Outcome);
  private
    started   : Boolean := False;
    completed : Boolean := False;
    result    : Adapter_Worker_Outcome := Adapter_Pending;
  end Adapter_Worker_State;

  protected body Adapter_Worker_State is
    procedure mark_started is
    begin
      started := True;
    end mark_started;

    procedure mark_completed (outcome : Adapter_Worker_Outcome) is
    begin
      result    := outcome;
      completed := True;
    end mark_completed;

    entry wait_started when started is
    begin
      null;
    end wait_started;

    entry wait_completed (outcome : out Adapter_Worker_Outcome)
      when completed is
    begin
      outcome := result;
    end wait_completed;
  end Adapter_Worker_State;

  task type Adapter_Worker
    (state     : access Adapter_Worker_State;
     combo     : Guiyom.Widget.Combo_Box.Combo_Box_Access;
     widget    : Guiyom.Widget.Widget_Access;
     operation : Adapter_Operation);

  task body Adapter_Worker is
  begin
    state.mark_started;

    begin
      case operation is
        when Count_Operation =>
          declare
            count : constant Natural :=
              Guiyom.Widget.Combo_Box.Tester.popup_adapter_item_count_for_test
                (combo.all);
          begin
            if count /= 1 then
              raise Program_Error with
                "Popup Adapter returned an unexpected item count.";
            end if;
          end;

        when Bind_Operation =>
          Guiyom.Widget.Combo_Box.Tester.bind_popup_adapter_widget_for_test
            (combo.all, widget, 1);
      end case;

      state.mark_completed (Adapter_Succeeded);
    exception
      when Program_Error =>
        state.mark_completed (Adapter_Program_Error);
      when others =>
        state.mark_completed (Adapter_Unexpected_Error);
    end;
  end Adapter_Worker;

  function wait_for_adapter_started (state : access Adapter_Worker_State)
  return Boolean is
  begin
    select
      state.wait_started;
      return True;
    or
      delay TEST_TIMEOUT;
      return False;
    end select;
  end wait_for_adapter_started;

  function wait_for_adapter_completed
    (state   : access Adapter_Worker_State;
     outcome : out Adapter_Worker_Outcome) return Boolean is
  begin
    select
      state.wait_completed (outcome);
      return True;
    or
      delay TEST_TIMEOUT;
      outcome := Adapter_Pending;
      return False;
    end select;
  end wait_for_adapter_completed;

  function completes_while_owner_sync_held (state : access Adapter_Worker_State)
  return Boolean
  is
    outcome : Adapter_Worker_Outcome;
  begin
    select
      state.wait_completed (outcome);
      return True;
    or
      delay OWNER_SYNC_BLOCK_PROBE_DELAY;
      return False;
    end select;
  end completes_while_owner_sync_held;

  procedure require_adapter_started
    (reporter : in out Clair.Test.Reporter.Context;
     state    : access Adapter_Worker_State;
     message  : String)
  is
    started : constant Boolean := wait_for_adapter_started (state);
  begin
    Clair.Test.Assertions.assert_true (reporter, started, message);

    if not started then
      raise Program_Error with message;
    end if;
  end require_adapter_started;

  procedure require_adapter_completed
    (reporter : in out Clair.Test.Reporter.Context;
     state    : access Adapter_Worker_State;
     message  : String)
  is
    outcome   : Adapter_Worker_Outcome;
    completed : constant Boolean :=
      wait_for_adapter_completed (state, outcome);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       completed and then outcome = Adapter_Succeeded,
       message);

    if not completed or else outcome /= Adapter_Succeeded then
      raise Program_Error with message;
    end if;
  end require_adapter_completed;

  type Callback_Combo is new Guiyom.Widget.Combo_Box.Object with record
    change_count : access Natural := null;
    destroy_slot : access Guiyom.Widget.Combo_Box.Combo_Box_Access := null;
    root_slot : access Guiyom.Widget.Widget_Access := null;
    focus_root : Guiyom.Widget.Widget_Access := null;
    focus_target : Guiyom.Widget.Widget_Access := null;
    return_focus : Boolean := False;
    indicator_seen : access Boolean := null;
    raise_after : Boolean := False;
  end record;

  type Callback_Combo_Access is access all Callback_Combo;

  overriding procedure on_selection_changed (self : in out Callback_Combo);

  overriding procedure on_selection_changed (self : in out Callback_Combo) is
  begin
    if self.change_count /= null then
      self.change_count.all := self.change_count.all + 1;
    end if;

    if self.indicator_seen /= null then
      self.indicator_seen.all := self.is_focus_visible;
    end if;
    if self.focus_root /= null then
      Guiyom.Widget.Tester.request_root_probe_focus_for_test
        (self.focus_root, self.focus_target);
      if self.return_focus then
        Guiyom.Widget.Tester.request_root_probe_focus_for_test
          (self.focus_root, self'unchecked_access, show_indicator => False);
      end if;
    end if;
    if self.raise_after then
      raise Constraint_Error with "Keyboard selection callback failure";
    end if;
    if self.root_slot /= null then
      Guiyom.Widget.destroy (self.root_slot.all);
    elsif self.destroy_slot /= null then
      Guiyom.Widget.Combo_Box.destroy (self.destroy_slot.all);
    end if;
  end on_selection_changed;

  procedure test_create_destroy_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    combo : Guiyom.Widget.Combo_Box.Combo_Box_Access := null;
  begin
    combo := Guiyom.Widget.Combo_Box.create;
    combo.add_item ("One");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       combo.get_item_count,
       1,
       "Created Combo_Box must be initialized and usable.");

    Guiyom.Widget.Combo_Box.destroy (combo);

    Clair.Test.Assertions.assert_true
      (reporter,
       combo = null,
       "Combo_Box.destroy must consume the heap owner access value.");
  exception
    when others =>
      Guiyom.Widget.Combo_Box.destroy (combo);
      raise;
  end test_create_destroy_contract;

  procedure test_initialize_is_single_attempt
    (reporter : in out Clair.Test.Reporter.Context)
  is
    combo : Guiyom.Widget.Combo_Box.Combo_Box_Access :=
      new Guiyom.Widget.Combo_Box.Object;
    retry_failed : Boolean := False;
  begin
    Guiyom.Widget.Combo_Box.initialize (combo.all);

    begin
      Guiyom.Widget.Combo_Box.initialize (combo.all);
    exception
      when Program_Error =>
        retry_failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       retry_failed,
       "Initialized Combo_Box must reject a second initialization attempt.");

    Guiyom.Widget.Combo_Box.destroy (combo);
  exception
    when others =>
      Guiyom.Widget.Combo_Box.destroy (combo);
      raise;
  end test_initialize_is_single_attempt;

  procedure test_failed_initialize_is_terminal
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe;
    combo : Guiyom.Widget.Combo_Box.Combo_Box_Access :=
      new Guiyom.Widget.Combo_Box.Object;
    first_failed : Boolean := False;
    retry_failed : Boolean := False;
  begin
    root.add_child (Guiyom.Widget.Widget_Access(combo));
    Guiyom.Widget.Tester.fail_next_root_layout_invalidation_for_test (root);

    begin
      Guiyom.Widget.Combo_Box.initialize (combo.all);
    exception
      when Program_Error =>
        first_failed := True;
    end;

    begin
      Guiyom.Widget.Combo_Box.initialize (combo.all);
    exception
      when Program_Error =>
        retry_failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       first_failed,
       "Injected Combo_Box initialization failure must propagate.");
    Clair.Test.Assertions.assert_true
      (reporter,
       retry_failed,
       "Failed Combo_Box initialization must be terminal.");

    Guiyom.Widget.Combo_Box.destroy (combo);
    Guiyom.Widget.destroy (root);
  exception
    when others =>
      Guiyom.Widget.Combo_Box.destroy (combo);
      Guiyom.Widget.destroy (root);
      raise;
  end test_failed_initialize_is_terminal;

  procedure test_uninitialized_api_is_rejected
    (reporter : in out Clair.Test.Reporter.Context)
  is
    combo : Guiyom.Widget.Combo_Box.Combo_Box_Access :=
      new Guiyom.Widget.Combo_Box.Object;
    rejected : Boolean := False;
  begin
    begin
      declare
        count : constant Natural := combo.get_item_count;
        pragma unreferenced (count);
      begin
        null;
      end;
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected,
       "Uninitialized Combo_Box public state must not be observable.");

    Guiyom.Widget.Combo_Box.destroy (combo);
  exception
    when others =>
      Guiyom.Widget.Combo_Box.destroy (combo);
      raise;
  end test_uninitialized_api_is_rejected;

  procedure test_selection_callback_semantics
    (reporter : in out Clair.Test.Reporter.Context)
  is
    changes : aliased Natural := 0;
    impl : Callback_Combo_Access := new Callback_Combo;
    combo : Guiyom.Widget.Combo_Box.Combo_Box_Access :=
      Guiyom.Widget.Combo_Box.Combo_Box_Access(impl);
  begin
    impl.change_count := changes'unchecked_access;
    Guiyom.Widget.Combo_Box.initialize (impl.all);

    impl.add_item ("One");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       changes,
       1,
       "First-item auto-selection must notify one semantic change.");

    impl.add_item ("Two");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       changes,
       1,
       "Adding an item without changing selection must not notify.");

    impl.set_selected_index (2);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       changes,
       2,
       "Direct semantic selection change must notify once.");

    impl.set_selected_index (2);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       changes,
       2,
       "Repeated selection must not notify.");

    impl.clear_items;
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       changes,
       3,
       "Clearing a selected model must notify one semantic change.");

    impl.clear_items;
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       changes,
       3,
       "Clearing an already unselected model must not notify.");

    Guiyom.Widget.Combo_Box.destroy (combo);
    impl := null;
  exception
    when others =>
      Guiyom.Widget.Combo_Box.destroy (combo);
      impl := null;
      raise;
  end test_selection_callback_semantics;

  procedure test_selection_callback_may_destroy
    (reporter : in out Clair.Test.Reporter.Context)
  is
    changes : aliased Natural := 0;
    impl : Callback_Combo_Access := new Callback_Combo;
    combo : aliased Guiyom.Widget.Combo_Box.Combo_Box_Access :=
      Guiyom.Widget.Combo_Box.Combo_Box_Access(impl);
  begin
    impl.change_count := changes'unchecked_access;
    Guiyom.Widget.Combo_Box.initialize (impl.all);
    impl.add_item ("One");
    impl.add_item ("Two");

    impl.destroy_slot := combo'unchecked_access;
    impl.set_selected_index (2);
    impl := null;

    Clair.Test.Assertions.assert_true
      (reporter,
       combo = null,
       "Selection callback must be allowed to destroy the Combo_Box.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       changes,
       2,
       "Destroying selection callback must run exactly once for the change.");
  exception
    when others =>
      Guiyom.Widget.Combo_Box.destroy (combo);
      impl := null;
      raise;
  end test_selection_callback_may_destroy;

  procedure test_popup_adapter_retains_owner
    (reporter : in out Clair.Test.Reporter.Context)
  is
    combo : Guiyom.Widget.Combo_Box.Combo_Box_Access :=
      Guiyom.Widget.Combo_Box.create;
    probe : Guiyom.Widget.List_View.List_View_Access := null;
  begin
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test (combo.all),
       0,
       "Fresh Combo_Box must not start with an Adapter lifetime hold.");

    probe :=
      Guiyom.Widget.Combo_Box.Tester.create_popup_adapter_probe_for_test
        (combo.all);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test (combo.all),
       1,
       "Popup List_View Adapter retain must hold the Combo_Box owner.");

    Guiyom.Widget.List_View.destroy (probe);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test (combo.all),
       0,
       "Popup List_View Adapter release must drop the owner lifetime hold.");

    Guiyom.Widget.Combo_Box.destroy (combo);
  exception
    when others =>
      Guiyom.Widget.List_View.destroy (probe);
      Guiyom.Widget.Combo_Box.destroy (combo);
      raise;
  end test_popup_adapter_retains_owner;

  procedure test_popup_build_failure_releases_list_adapter
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe;
    combo : Guiyom.Widget.Combo_Box.Combo_Box_Access :=
      new Guiyom.Widget.Combo_Box.Object;
    baseline_refs : Natural := 0;
    raised_error  : Boolean := False;
    key_press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key  =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Space, others => <>),
          others => <>),
       others => <>);
    key_release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Release,
       key  =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Space, others => <>),
          others => <>),
       others => <>);
  begin
    Guiyom.Widget.Combo_Box.initialize (combo.all);
    root.add_child (Guiyom.Widget.Widget_Access(combo));
    combo.add_item ("One");

    baseline_refs :=
      Guiyom.Widget.Tester.active_reference_count_for_test (combo.all);

    -- Async popup construction no longer queries the owner's scale. This
    -- detached root instead rejects publication after the List and panel have
    -- been constructed, exercising rollback of the Adapter owner retain.

    combo.dispatch_event (Guiyom.Events.Key_Press, key_press'access);

    begin
      combo.dispatch_event (Guiyom.Events.Key_Release, key_release'access);
    exception
      when failure : Program_Error =>
        raised_error := Ada.Exceptions.Exception_Message (failure) =
          "Combo_Box popup requires an owning Window.";
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       raised_error,
       "The exact post-construction publication failure must propagate.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test (combo.all),
       baseline_refs,
       "Failed popup construction must release the List_View Adapter owner "
       & "retain.");

    Guiyom.Widget.Combo_Box.destroy (combo);
    Guiyom.Widget.destroy (root);
  exception
    when others =>
      Guiyom.Widget.Combo_Box.destroy (combo);
      Guiyom.Widget.destroy (root);
      raise;
  end test_popup_build_failure_releases_list_adapter;

  procedure test_c_invalid_selection_is_contained
    (reporter : in out Clair.Test.Reporter.Context)
  is
    combo : Guiyom.Widget.Combo_Box.Combo_Box_Access :=
      Guiyom.Widget.Combo_Box.create;
    c_combo : constant Guiyom.C.Widget :=
      Guiyom.C.Widget
        (Guiyom.Widget_Address_Testing.to_address
           (Guiyom.Widget.Widget_Access(combo)));
    oversized_escaped : Boolean := False;
    negative_escaped  : Boolean := False;
  begin
    combo.add_item ("One");
    combo.add_item ("Two");

    Guiyom.C.widget_combo_box_set_selected_index (c_combo, 2);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       combo.get_selected_index,
       2,
       "C Combo_Box wrapper must accept a valid selection index.");

    begin
      Guiyom.C.widget_combo_box_set_selected_index (c_combo, 3);
    exception
      when others =>
        oversized_escaped := True;
    end;

    Clair.Test.Assertions.assert_false
      (reporter,
       oversized_escaped,
       "Out-of-range Combo_Box selection must not escape the C boundary.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       combo.get_selected_index,
       2,
       "Rejected out-of-range C selection must preserve selection state.");

    begin
      Guiyom.C.widget_combo_box_set_selected_index (c_combo, -1);
    exception
      when others =>
        negative_escaped := True;
    end;

    Clair.Test.Assertions.assert_false
      (reporter,
       negative_escaped,
       "Negative Combo_Box selection must not escape the C boundary.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       combo.get_selected_index,
       2,
       "Rejected negative C selection must preserve selection state.");

    Guiyom.Widget.Combo_Box.destroy (combo);
  exception
    when others =>
      Guiyom.Widget.Combo_Box.destroy (combo);
      raise;
  end test_c_invalid_selection_is_contained;

  procedure run_popup_adapter_owner_sync_probe
    (reporter          : in out Clair.Test.Reporter.Context;
     operation         : Adapter_Operation;
     blocked_message   : String;
     completed_message : String)
  is
    combo : Guiyom.Widget.Combo_Box.Combo_Box_Access :=
      Guiyom.Widget.Combo_Box.create;
    probe : Guiyom.Widget.List_View.List_View_Access := null;
    row   : Guiyom.Widget.Widget_Access := null;
    token : Guiyom.Widget.Lock_Token;
    lock_owned : Boolean := False;
  begin
    combo.add_item ("One");
    probe :=
      Guiyom.Widget.Combo_Box.Tester.create_popup_adapter_probe_for_test
        (combo.all);

    if operation = Bind_Operation then
      row :=
        Guiyom.Widget.Combo_Box.Tester.create_popup_adapter_widget_for_test
          (combo.all);
    end if;

    Guiyom.Widget.acquire (combo.all, token);
    lock_owned := True;

    declare
      state  : aliased Adapter_Worker_State;
      worker : Adapter_Worker (state'access, combo, row, operation);
      pragma unreferenced (worker);
    begin
      begin
        require_adapter_started
          (reporter,
           state'access,
           "Popup Adapter owner-state synchronization worker did not start.");

        Clair.Test.Assertions.assert_true
          (reporter,
           not completes_while_owner_sync_held (state'access),
           blocked_message);

        Guiyom.Widget.release (token);
        lock_owned := False;

        require_adapter_completed (reporter, state'access, completed_message);
      exception
        when others =>
          if lock_owned then
            Guiyom.Widget.release (token);
            lock_owned := False;
          end if;
          raise;
      end;
    end;

    Guiyom.Widget.destroy (row);
    Guiyom.Widget.List_View.destroy (probe);
    Guiyom.Widget.Combo_Box.destroy (combo);
  exception
    when others =>
      if lock_owned then
        Guiyom.Widget.release (token);
      end if;
      Guiyom.Widget.destroy (row);
      Guiyom.Widget.List_View.destroy (probe);
      Guiyom.Widget.Combo_Box.destroy (combo);
      raise;
  end run_popup_adapter_owner_sync_probe;

  procedure test_popup_adapter_count_serializes_with_owner
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    run_popup_adapter_owner_sync_probe
      (reporter,
       Count_Operation,
       "Popup Adapter item count must wait for Combo_Box owner-state "
       & "synchronization.",
       "Popup Adapter count must complete after Combo_Box owner-state "
       & "synchronization is released.");
  end test_popup_adapter_count_serializes_with_owner;

  procedure test_popup_adapter_bind_serializes_with_owner
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    run_popup_adapter_owner_sync_probe
      (reporter,
       Bind_Operation,
       "Popup Adapter bind must wait for Combo_Box owner-state "
       & "synchronization.",
       "Popup Adapter bind must complete after Combo_Box owner-state "
       & "synchronization is released.");
  end test_popup_adapter_bind_serializes_with_owner;

  procedure test_arrow_keys_reveal_focus
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe;
    combo : constant Guiyom.Widget.Combo_Box.Combo_Box_Access :=
      Guiyom.Widget.Combo_Box.create;
    widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(combo);
    key : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key => (logical_key =>
                 (standard => Guiyom.Events.Standard_Down, others => <>),
               others => <>), others => <>);
  begin
    root.add_child (widget);
    combo.add_item ("One");
    combo.add_item ("Two");
    combo.set_selected_index (1);
    for attempt in 1 .. 2 loop
      Guiyom.Widget.Tester.request_root_probe_focus_for_test
        (root, widget, show_indicator => False);
      combo.dispatch_event (Guiyom.Events.Key_Press, key'access);
      Clair.Test.Assertions.assert_true
        (reporter, combo.is_focus_visible and then
         combo.get_selected_index = 2,
         "Accepted Combo arrow or endpoint must reveal current focus.");
    end loop;
    combo.clear_items;
    Guiyom.Widget.Tester.request_root_probe_focus_for_test
      (root, widget, show_indicator => False);
    combo.dispatch_event (Guiyom.Events.Key_Press, key'access);
    Clair.Test.Assertions.assert_true
      (reporter, not combo.is_focus_visible,
       "Empty Combo arrow navigation must not promote focus.");
    Guiyom.Widget.destroy (root);
  exception
    when others =>
      if root /= null then Guiyom.Widget.destroy (root); end if;
      raise;
  end test_arrow_keys_reveal_focus;

  procedure test_keyboard_selection_reentry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : aliased Guiyom.Widget.Widget_Access := null;
    combo : aliased Guiyom.Widget.Combo_Box.Combo_Box_Access := null;
    impl : Callback_Combo_Access := null;
    other : Guiyom.Widget.Widget_Access := null;
    seen : aliased Boolean := False;
    failed : Boolean;
    key : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key => (logical_key =>
                 (standard => Guiyom.Events.Standard_Down, others => <>),
               others => <>), others => <>);
  begin
    for mode in 0 .. 5 loop
      root := Guiyom.Widget.Tester.create_root_endpoint_probe;
      impl := new Callback_Combo;
      combo := Guiyom.Widget.Combo_Box.Combo_Box_Access(impl);
      Guiyom.Widget.Combo_Box.initialize (impl.all);
      root.add_child (Guiyom.Widget.Widget_Access(combo));
      other := Guiyom.Widget.Widget_Access(Guiyom.Widget.Combo_Box.create);
      root.add_child (other);
      combo.add_item ("One");
      combo.add_item ("Two");
      Guiyom.Widget.Tester.request_root_probe_focus_for_test
        (root, Guiyom.Widget.Widget_Access(combo), show_indicator => False);
      seen := False;
      impl.indicator_seen := seen'unchecked_access;
      case mode is
        when 0 => impl.destroy_slot := combo'unchecked_access;
        when 1 => impl.root_slot := root'unchecked_access;
        when 2 | 3 =>
          impl.focus_root := root;
          impl.focus_target := other;
          impl.return_focus := mode = 3;
        when 4 => impl.raise_after := True;
        when 5 =>
          Guiyom.Widget.Tester.fail_next_root_layout_invalidation_for_test
            (root, constraint_failure => True);
      end case;
      failed := False;
      begin
        combo.dispatch_event (Guiyom.Events.Key_Press, key'access);
      exception
        when failure : Constraint_Error =>
          failed := True;
          Clair.Test.Assertions.assert_true
            (reporter,
             Ada.Exceptions.Exception_Message (failure) =
               (if mode = 4 then "Keyboard selection callback failure"
                else "Guiyom.Widget.Tester: injected root layout " &
                     "constraint failure"),
             "Keyboard selection must preserve the first failure.");
      end;
      if mode = 1 then
        combo := null;
        impl := null;
        other := null;
      end if;
      Clair.Test.Assertions.assert_true
        (reporter, failed = (mode >= 4) and then seen = (mode /= 5),
         "Selection callback sees committed indication; projection failure " &
         "does not manufacture a callback.");
      case mode is
        when 0 =>
          Clair.Test.Assertions.assert_true
            (reporter, combo = null, "Keyboard callback may destroy owner.");
        when 1 =>
          Clair.Test.Assertions.assert_true
            (reporter, root = null, "Keyboard callback may destroy root.");
        when 2 =>
          Clair.Test.Assertions.assert_true
            (reporter, other.is_focused and then not combo.is_focus_visible,
             "Settling old indication must not steal newer focus.");
        when 3 =>
          Clair.Test.Assertions.assert_true
            (reporter, combo.is_focused and then not combo.is_focus_visible,
             "Settling old indication must preserve callback ABA intent.");
        when 4 | 5 =>
          Clair.Test.Assertions.assert_true
            (reporter, combo.get_selected_index = 2 and then
             combo.is_focus_visible,
             "Committed selection and indication survive later failure.");
      end case;
      if root /= null then Guiyom.Widget.destroy (root); end if;
      combo := null;
      impl := null;
    end loop;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin
          if root /= null then Guiyom.Widget.destroy (root); end if;
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end test_keyboard_selection_reentry;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Combo keyboard selection reentry and failure settlement",
       test_keyboard_selection_reentry'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Combo arrows reveal admitted keyboard focus",
       test_arrow_keys_reveal_focus'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Combo_Box C wrapper contains invalid selection",
       test_c_invalid_selection_is_contained'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Combo_Box popup build failure releases list Adapter",
       test_popup_build_failure_releases_list_adapter'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Combo_Box popup Adapter count serializes with owner state",
       test_popup_adapter_count_serializes_with_owner'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Combo_Box popup Adapter bind serializes with owner state",
       test_popup_adapter_bind_serializes_with_owner'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Combo_Box popup Adapter retains owner",
       test_popup_adapter_retains_owner'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Combo_Box selection callback semantics",
       test_selection_callback_semantics'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Combo_Box selection callback may destroy owner",
       test_selection_callback_may_destroy'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Combo_Box create and destroy contract",
       test_create_destroy_contract'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Combo_Box initialization is single attempt",
       test_initialize_is_single_attempt'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Combo_Box failed initialization is terminal",
       test_failed_initialize_is_terminal'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Combo_Box rejects uninitialized API access",
       test_uninitialized_api_is_rejected'access);
  end run;

end Tests.Combo_Box_Lifecycle;

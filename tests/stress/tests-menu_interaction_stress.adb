-- ============================================================================
-- tests-menu_interaction_stress.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom.Actions;
with Guiyom.Actions.Tester;
with Guiyom.Events;
with Guiyom.Menus;
with Guiyom.Menus.Snapshots;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Widget;
with Guiyom.Widget.Menu_Bar;
with Guiyom.Widget.Menu_Bar.Tester;
with Guiyom.Widget.Menu_Item_View;
with Guiyom.Widget.Menu_View;
with Guiyom.Widget.Menu_View.Tester;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Presentation;
with Guiyom.Widget.Window.Tester;
with System;
with System.Address_To_Access_Conversions;

package body Tests.Menu_Interaction_Stress is

  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Widget.Menu_Bar.Menu_Bar_Access;
  use type Guiyom.Widget.Menu_View.Menu_View_Access;
  use type Guiyom.Widget.Window.Presentation.Overlay_Id;
  use type Guiyom.Actions.Action_Access;
  use type Guiyom.Coord;

  ITERATIONS : constant Positive := 100_000;
  CHECK_INTERVAL : constant Positive := 10_000;
  COMPLETE_CYCLE_ITERATIONS : constant Positive := 10_000;

  type Cycle_State is record
    execution_count : Natural := 0;
    destroy_count   : Natural := 0;
  end record;

  package Cycle_State_Conversions is new System.Address_To_Access_Conversions
    (Cycle_State);

  function cycle_state_address
    (state : access Cycle_State) return System.Address is
  begin
    return Cycle_State_Conversions.to_address
      (Cycle_State_Conversions.Object_Pointer'(state.all'unchecked_access));
  end cycle_state_address;

  procedure on_cycle_execute (user_data : System.Address)
  is
    state : constant Cycle_State_Conversions.Object_Pointer :=
      Cycle_State_Conversions.to_pointer (user_data);
  begin
    state.execution_count := state.execution_count + 1;
  end on_cycle_execute;

  procedure on_cycle_destroy (user_data : System.Address)
  is
    state : constant Cycle_State_Conversions.Object_Pointer :=
      Cycle_State_Conversions.to_pointer (user_data);
  begin
    state.destroy_count := state.destroy_count + 1;
  end on_cycle_destroy;

  procedure append_owned_submenu
    (model   : not null Guiyom.Menus.Menu_Model_Access;
     label   : String;
     submenu : in out Guiyom.Menus.Menu_Model_Access) is
  begin
    Guiyom.Menus.append_submenu (model.all, label, submenu);
    submenu := null;
  end append_owned_submenu;

  procedure append_owned_action
    (model  : not null Guiyom.Menus.Menu_Model_Access;
     label  : String;
     action : in out Guiyom.Actions.Action_Access) is
  begin
    Guiyom.Menus.append_item (model.all, label, action);
    action := null;
  end append_owned_action;

  procedure destroy_bar
    (bar : in out Guiyom.Widget.Menu_Bar.Menu_Bar_Access)
  is
    widget : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(bar);
  begin
    if widget /= null then
      Guiyom.Widget.destroy (widget);
    end if;
    bar := null;
  end destroy_bar;

  procedure destroy_view
    (view : in out Guiyom.Widget.Menu_View.Menu_View_Access)
  is
    widget : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(view);
  begin
    if widget /= null then
      Guiyom.Widget.destroy (widget);
    end if;
    view := null;
  end destroy_view;

  procedure release_hold (value : in out Guiyom.Widget.Widget_Access) is
  begin
    if value /= null then
      Guiyom.Widget.release_live (value);
      value := null;
    end if;
  end release_hold;

  procedure dispatch_key_press
    (window : Guiyom.Widget.Window.Handle;
     key    : Guiyom.Events.Standard_Key)
  is
    event : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key =>
         (logical_key => (standard => key, others => <>),
          others => <>),
       others => <>);
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Key_Press, event'access);
  end dispatch_key_press;

  procedure dispatch_key_release
    (window : Guiyom.Widget.Window.Handle;
     key    : Guiyom.Events.Standard_Key)
  is
    event : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Release,
       key =>
         (logical_key => (standard => key, others => <>),
          others => <>),
       others => <>);
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Key_Release, event'access);
  end dispatch_key_release;

  procedure test_topology_scan_scaling
    (reporter : in out Clair.Test.Reporter.Context)
  is
    SMALL_ROOT_COUNT : constant Positive := 4;
    LARGE_ROOT_COUNT : constant Positive := 256;
    TARGET_CHILD_COUNT : constant Positive := 2;

    small_bar : Guiyom.Widget.Menu_Bar.Menu_Bar_Access := null;
    large_bar : Guiyom.Widget.Menu_Bar.Menu_Bar_Access := null;
    small_view : Guiyom.Widget.Menu_View.Menu_View_Access := null;
    large_view : Guiyom.Widget.Menu_View.Menu_View_Access := null;
    small_projected_view : Guiyom.Widget.Menu_View.Menu_View_Access := null;
    large_projected_view : Guiyom.Widget.Menu_View.Menu_View_Access := null;

    small_root_work : Natural := 0;
    large_root_work : Natural := 0;
    small_root_position : Natural := 0;
    large_root_position : Natural := 0;
    small_child_work : Natural := 0;
    large_child_work : Natural := 0;
    small_child_matches : Natural := 0;
    large_child_matches : Natural := 0;

    function build_topology
      (root_count : Positive) return Guiyom.Menus.Menu_Model_Access
    is
      root : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
      submenu : Guiyom.Menus.Menu_Model_Access := null;
    begin
      for ordinal in 1 .. root_count loop
        submenu := Guiyom.Menus.create;
        if ordinal = 1 then
          for child in 1 .. TARGET_CHILD_COUNT loop
            pragma Unreferenced (child);
            Guiyom.Menus.append_separator (submenu.all);
          end loop;
        end if;

        append_owned_submenu
          (root,
           "Root" & Positive'image (ordinal),
           submenu);
      end loop;
      return root;
    exception
      when others =>
        Guiyom.Menus.destroy (submenu);
        Guiyom.Menus.destroy (root);
        raise;
    end build_topology;

    procedure make_bar
      (root_count : Positive;
       bar        : out Guiyom.Widget.Menu_Bar.Menu_Bar_Access)
    is
      root : Guiyom.Menus.Menu_Model_Access := build_topology (root_count);
    begin
      bar := Guiyom.Widget.Menu_Bar.create (root);
      Guiyom.Menus.destroy (root);
    exception
      when others =>
        Guiyom.Menus.destroy (root);
        destroy_bar (bar);
        raise;
    end make_bar;

    procedure make_view
      (root_count : Positive;
       view       : out Guiyom.Widget.Menu_View.Menu_View_Access)
    is
      root : Guiyom.Menus.Menu_Model_Access := build_topology (root_count);
    begin
      view := Guiyom.Widget.Menu_View.create (root);
      Guiyom.Menus.destroy (root);
    exception
      when others =>
        Guiyom.Menus.destroy (root);
        destroy_view (view);
        raise;
    end make_view;

    procedure make_projected_view
      (root_count : Positive;
       view       : out Guiyom.Widget.Menu_View.Menu_View_Access)
    is
      root : Guiyom.Menus.Menu_Model_Access := build_topology (root_count);
      snapshot : Guiyom.Menus.Snapshots.Snapshot;
      parent_position : Positive;
    begin
      Guiyom.Menus.Snapshots.capture (snapshot, root);
      parent_position :=
        Guiyom.Menus.Snapshots.direct_child_position_at (snapshot, 0, 1);
      view := Guiyom.Widget.Menu_View.create (snapshot, parent_position);
      Guiyom.Menus.Snapshots.clear (snapshot);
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
        destroy_view (view);
        raise;
    end make_projected_view;

    procedure cleanup is
    begin
      destroy_view (large_projected_view);
      destroy_view (small_projected_view);
      destroy_view (large_view);
      destroy_view (small_view);
      destroy_bar (large_bar);
      destroy_bar (small_bar);
    exception
      when others =>
        null;
    end cleanup;
  begin
    make_bar (SMALL_ROOT_COUNT, small_bar);
    make_bar (LARGE_ROOT_COUNT, large_bar);
    make_view (SMALL_ROOT_COUNT, small_view);
    make_view (LARGE_ROOT_COUNT, large_view);
    make_projected_view (SMALL_ROOT_COUNT, small_projected_view);
    make_projected_view (LARGE_ROOT_COUNT, large_projected_view);

    Guiyom.Widget.Menu_Bar.Tester.root_position_scan_probe_for_test
      (small_bar.all,
       SMALL_ROOT_COUNT,
       small_root_work,
       small_root_position);
    Guiyom.Widget.Menu_Bar.Tester.root_position_scan_probe_for_test
      (large_bar.all,
       LARGE_ROOT_COUNT,
       large_root_work,
       large_root_position);

    Clair.Test.Assertions.assert_true
      (reporter,
       small_root_position = SMALL_ROOT_COUNT and then
       large_root_position = LARGE_ROOT_COUNT and then
       small_root_work = SMALL_ROOT_COUNT and then
       large_root_work = LARGE_ROOT_COUNT,
       "Root-header Snapshot lookup work must equal the requested last-root ordinal in both small and large topologies.");

    Clair.Test.Assertions.assert_true
      (reporter,
       large_root_work =
         small_root_work * (LARGE_ROOT_COUNT / SMALL_ROOT_COUNT),
       "Root-switch structural work must remain proportional only to the admitted root-local header range.");

    Guiyom.Widget.Menu_View.Tester.direct_child_scan_probe_for_test
      (small_view.all,
       parent_position => 1,
       visited         => small_child_work,
       matched         => small_child_matches);
    Guiyom.Widget.Menu_View.Tester.direct_child_scan_probe_for_test
      (large_view.all,
       parent_position => 1,
       visited         => large_child_work,
       matched         => large_child_matches);

    Clair.Test.Assertions.assert_true
      (reporter,
       small_child_matches = TARGET_CHILD_COUNT and then
       large_child_matches = TARGET_CHILD_COUNT,
       "Topology-scaling fixture must hold the target submenu direct-child count constant.");

    Clair.Test.Assertions.assert_true
      (reporter,
       small_child_work = TARGET_CHILD_COUNT and then
       large_child_work = TARGET_CHILD_COUNT and then
       large_child_work = small_child_work,
       "Direct-child discovery work must depend only on the target parent range after Snapshot indexing, not on unrelated topology.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Menu_View.Tester.snapshot_length_for_test
         (small_projected_view.all) = TARGET_CHILD_COUNT and then
       Guiyom.Widget.Menu_View.Tester.snapshot_length_for_test
         (large_projected_view.all) = TARGET_CHILD_COUNT,
       "Projected Menu_View ownership must retain only the selected submenu subtree, not unrelated source Snapshot topology.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_topology_scan_scaling;

  procedure test_complete_action_cycles
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state : aliased Cycle_State;
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    root : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    file_menu : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action_transfer : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create
        (name       => "complete-cycle",
         callback   => on_cycle_execute'access,
         user_data  => cycle_state_address (state'access),
         destroy_cb => on_cycle_destroy'access);
    action_hold : Guiyom.Actions.Action_Access := null;
    bar : Guiyom.Widget.Menu_Bar.Menu_Bar_Access := null;
    row : Guiyom.Widget.Widget_Access := null;
    header : Guiyom.Widget.Widget_Access := null;
    session_initialized : Boolean := False;
    baseline_bar_refs : Natural := 0;
    baseline_header_refs : Natural := 0;
    baseline_action_refs : Natural := 0;

    procedure finalize_session is
    begin
      if session_initialized then
        begin
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        exception
          when others =>
            session_initialized := False;
            raise;
        end;
        session_initialized := False;
      end if;
    end finalize_session;

    procedure cleanup is
    begin
      if not window.is_null then
        begin
          Guiyom.Widget.Window.Presentation.hide_popup (window);
        exception
          when others =>
            null;
        end;
      end if;

      release_hold (header);
      release_hold (row);
      destroy_bar (bar);

      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;

      Guiyom.Menus.destroy (root);
      Guiyom.Menus.destroy (file_menu);
      Guiyom.Actions.release (action_transfer);
      Guiyom.Actions.release (action_hold);

      finalize_session;
    exception
      when others =>
        null;
    end cleanup;

    procedure require_closed_baseline (iteration : Positive) is
    begin
      if state.execution_count /= iteration or else
         Guiyom.Widget.Window.Tester.overlay_count_for_test (window) /= 0 or else
         Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) /= 0 or else
         Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) /= 0 or else
         not header.is_focused or else
         Guiyom.Widget.Tester.active_reference_count_for_test (bar.all) /=
           baseline_bar_refs or else
         Guiyom.Widget.Tester.active_reference_count_for_test (header.all) /=
           baseline_header_refs or else
         Guiyom.Actions.Tester.reference_count_for_test (action_hold.all) /=
           baseline_action_refs
      then
        raise Program_Error with
          "complete Menu action cycle failed to return ownership/authority to baseline";
      end if;
    end require_closed_baseline;
  begin
    -- Keep one explicit observation hold while transferring the original
    -- Action reference into the source Menu tree. Once Menu_Bar captures and
    -- the source tree is destroyed, the stable closed-state count is exactly
    -- observer + Menu_Bar Snapshot.
    Guiyom.Actions.retain (action_transfer.all);
    action_hold := action_transfer;
    append_owned_action (file_menu, "Run", action_transfer);
    append_owned_submenu (root, "File", file_menu);

    bar := Guiyom.Widget.Menu_Bar.create (root);
    Guiyom.Menus.destroy (root);

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 640, height => 480),
       title               => "Menu complete-cycle stress");
    Guiyom.Widget.Window.Tester.arrange_for_test
      (window, (x => 0, y => 0, width => 640, height => 480));
    window.add_child (Guiyom.Widget.Widget_Access(bar));

    bar.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.finite_limit (640)),
        vertical   => (minimum => 0, maximum => Guiyom.finite_limit (480))));
    declare
      size : constant Guiyom.Size := bar.get_measure_result.preferred;
    begin
      bar.arrange
        ((x => 0,
          y => 0,
          width => 640,
          height => Guiyom.Coord(size.height)));
    end;

    row := Guiyom.Widget.Tester.retain_child_for_test (bar.all, 1);
    header := Guiyom.Widget.Tester.retain_child_for_test (row.all, 1);
    release_hold (row);

    window.request_widget_focus (header);
    baseline_bar_refs :=
      Guiyom.Widget.Tester.active_reference_count_for_test (bar.all);
    baseline_header_refs :=
      Guiyom.Widget.Tester.active_reference_count_for_test (header.all);
    baseline_action_refs :=
      Guiyom.Actions.Tester.reference_count_for_test (action_hold.all);

    Clair.Test.Assertions.assert_true
      (reporter,
       baseline_action_refs = 2 and then
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 0 and then
       header.is_focused,
       "Complete-cycle fixture must begin with exactly observer+Menu_Bar Action ownership and no popup.");

    for iteration in 1 .. COMPLETE_CYCLE_ITERATIONS loop
      -- Down opens the root and moves focus into its first selectable Action.
      dispatch_key_press (window, Guiyom.Events.Standard_Down);

      if Guiyom.Widget.Window.Tester.overlay_count_for_test (window) /= 1 or else
         Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) /= 1 or else
         Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) /= 1
      then
        raise Program_Error with
          "complete Menu action cycle failed to establish exactly one root popup";
      end if;

      -- Enter release performs semantic Action activation: popup retirement
      -- first, callback second, activation hold release last.
      dispatch_key_press (window, Guiyom.Events.Standard_Enter);
      dispatch_key_release (window, Guiyom.Events.Standard_Enter);

      require_closed_baseline (iteration);
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       state.execution_count = COMPLETE_CYCLE_ITERATIONS and then
       state.destroy_count = 0 and then
       Guiyom.Actions.Tester.reference_count_for_test (action_hold.all) =
         baseline_action_refs and then
       Guiyom.Widget.Tester.active_reference_count_for_test (bar.all) =
         baseline_bar_refs and then
       Guiyom.Widget.Tester.active_reference_count_for_test (header.all) =
         baseline_header_refs and then
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 0 and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 0,
       "10,000 complete open/action/dismiss cycles must preserve exact Action/Widget retains and return popup authority to zero.");

    destroy_bar (bar);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Actions.Tester.reference_count_for_test (action_hold.all) = 1 and then
       state.destroy_count = 0,
       "Destroying Menu_Bar after complete-cycle stress must release its sole Snapshot Action hold.");

    Guiyom.Actions.release (action_hold);
    Clair.Test.Assertions.assert_true
      (reporter,
       action_hold = null and then state.destroy_count = 1,
       "Releasing the final observer Action hold after stress must destroy the Action exactly once.");

    release_hold (header);
    Guiyom.Widget.Window.destroy (window);
    finalize_session;
  exception
    when others =>
      cleanup;
      raise;
  end test_complete_action_cycles;

  procedure test_menu_bar_hot_paths
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    root : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    first_menu : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    second_menu : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    bar : Guiyom.Widget.Menu_Bar.Menu_Bar_Access := null;
    row : Guiyom.Widget.Widget_Access := null;
    first_header : Guiyom.Widget.Widget_Access := null;
    second_header : Guiyom.Widget.Widget_Access := null;
    session_initialized : Boolean := False;
    stable_id : Guiyom.Widget.Window.Presentation.Overlay_Id :=
      Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
    baseline_bar_refs : Natural := 0;
    baseline_first_refs : Natural := 0;
    baseline_second_refs : Natural := 0;
    enter_event : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Enter, others => <>);

    procedure cleanup is
    begin
      if not window.is_null then
        begin
          Guiyom.Widget.Window.Presentation.hide_popup (window);
        exception
          when others =>
            null;
        end;
      end if;

      release_hold (second_header);
      release_hold (first_header);
      release_hold (row);
      destroy_bar (bar);

      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;

      Guiyom.Menus.destroy (root);
      Guiyom.Menus.destroy (first_menu);
      Guiyom.Menus.destroy (second_menu);

      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    exception
      when others =>
        null;
    end cleanup;
  begin
    append_owned_submenu (root, "First", first_menu);
    append_owned_submenu (root, "Second", second_menu);

    bar := Guiyom.Widget.Menu_Bar.create (root);
    Guiyom.Menus.destroy (root);

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 640, height => 480),
       title               => "Menu interaction stress");
    Guiyom.Widget.Window.Tester.arrange_for_test
      (window, (x => 0, y => 0, width => 640, height => 480));
    window.add_child (Guiyom.Widget.Widget_Access(bar));

    bar.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.finite_limit (640)),
        vertical   => (minimum => 0, maximum => Guiyom.finite_limit (480))));
    declare
      size : constant Guiyom.Size := bar.get_measure_result.preferred;
    begin
      bar.arrange
        ((x => 0,
          y => 0,
          width => 640,
          height => Guiyom.Coord(size.height)));
    end;

    row := Guiyom.Widget.Tester.retain_child_for_test (bar.all, 1);
    first_header := Guiyom.Widget.Tester.retain_child_for_test (row.all, 1);
    second_header := Guiyom.Widget.Tester.retain_child_for_test (row.all, 2);
    release_hold (row);

    window.request_widget_focus (first_header);
    dispatch_key_press (window, Guiyom.Events.Standard_Enter);
    dispatch_key_release (window, Guiyom.Events.Standard_Enter);

    stable_id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       stable_id /= Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID and then
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 1 and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 1 and then
       first_header.is_focused,
       "Menu_Bar stress fixture must begin with one authoritative focused root.");

    baseline_bar_refs :=
      Guiyom.Widget.Tester.active_reference_count_for_test (bar.all);
    baseline_first_refs :=
      Guiyom.Widget.Tester.active_reference_count_for_test (first_header.all);
    baseline_second_refs :=
      Guiyom.Widget.Tester.active_reference_count_for_test (second_header.all);

    for iteration in 1 .. ITERATIONS loop
      first_header.dispatch_event
        (Guiyom.Events.Mouse_Enter, enter_event'access);

      if iteration mod CHECK_INTERVAL = 0 and then
         (Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) /=
            stable_id or else
          Guiyom.Widget.Window.Tester.overlay_count_for_test (window) /= 1 or else
          Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) /= 1)
      then
        raise Program_Error with
          "Menu_Bar equivalent-hover stress changed root authority";
      end if;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) =
         stable_id and then
       Guiyom.Widget.Tester.active_reference_count_for_test (bar.all) =
         baseline_bar_refs and then
       Guiyom.Widget.Tester.active_reference_count_for_test (first_header.all) =
         baseline_first_refs and then
       Guiyom.Widget.Tester.active_reference_count_for_test (second_header.all) =
         baseline_second_refs,
       "100,000 equivalent active-header hover events must preserve popup " &
       "identity and Widget retain counts.");

    for iteration in 1 .. ITERATIONS loop
      dispatch_key_press (window, Guiyom.Events.Standard_Right);

      if iteration mod CHECK_INTERVAL = 0 and then
         (Guiyom.Widget.Window.Tester.overlay_count_for_test (window) /= 1 or else
          Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) /= 1 or else
          Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) /= 1)
      then
        raise Program_Error with
          "Menu_Bar root-switch stress accumulated popup state";
      end if;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       first_header.is_focused and then not second_header.is_focused and then
       Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) /=
         stable_id and then
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 1 and then
       Guiyom.Widget.Tester.active_reference_count_for_test (bar.all) =
         baseline_bar_refs and then
       Guiyom.Widget.Tester.active_reference_count_for_test (first_header.all) =
         baseline_first_refs and then
       Guiyom.Widget.Tester.active_reference_count_for_test (second_header.all) =
         baseline_second_refs,
       "100,000 root sibling switches must end at the exact root without " &
       "retain or overlay growth.");

    Guiyom.Widget.Window.Presentation.hide_popup (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 0 and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 0,
       "Menu_Bar stress teardown must return overlay storage to baseline.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_menu_bar_hot_paths;

  procedure test_menu_view_pointer_hot_path
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state : aliased Cycle_State;
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    root : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    first_action : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create
        (name       => "pointer-first",
         callback   => on_cycle_execute'access,
         user_data  => cycle_state_address (state'access),
         destroy_cb => on_cycle_destroy'access);
    second_action : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create
        (name       => "pointer-second",
         callback   => on_cycle_execute'access,
         user_data  => cycle_state_address (state'access),
         destroy_cb => on_cycle_destroy'access);
    view : Guiyom.Widget.Menu_View.Menu_View_Access := null;
    column : Guiyom.Widget.Widget_Access := null;
    first_row : Guiyom.Widget.Widget_Access := null;
    second_row : Guiyom.Widget.Widget_Access := null;
    session_initialized : Boolean := False;
    stable_id : Guiyom.Widget.Window.Presentation.Overlay_Id :=
      Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
    baseline_first_refs : Natural := 0;
    baseline_second_refs : Natural := 0;

    procedure dispatch_motion
      (target : not null Guiyom.Widget.Widget_Access)
    is
      x : Guiyom.Coord;
      y : Guiyom.Coord;
      event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Motion,
         motion => (x => 0, y => 0),
         others => <>);
    begin
      target.get_absolute_position (x, y);
      event.motion := (x => x + 1, y => y + 1);
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Mouse_Motion, event'access);
    end dispatch_motion;

    procedure dispatch_outside_motion is
      event : aliased constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Motion,
         motion => (x => 0, y => 0),
         others => <>);
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Mouse_Motion, event'access);
    end dispatch_outside_motion;

    function hovered
      (item : not null Guiyom.Widget.Widget_Access) return Boolean is
    begin
      return Guiyom.Widget.Menu_Item_View.Object'class(item.all).is_hovered;
    end hovered;

    procedure cleanup is
    begin
      if not window.is_null then
        begin
          Guiyom.Widget.Window.Presentation.hide_popup (window);
        exception
          when others =>
            null;
        end;
      end if;

      release_hold (second_row);
      release_hold (first_row);
      release_hold (column);
      destroy_view (view);

      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;

      Guiyom.Menus.destroy (root);
      Guiyom.Actions.release (first_action);
      Guiyom.Actions.release (second_action);

      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    exception
      when others =>
        null;
    end cleanup;
  begin
    append_owned_action (root, "First", first_action);
    append_owned_action (root, "Second", second_action);

    view := Guiyom.Widget.Menu_View.create (root);
    Guiyom.Menus.destroy (root);

    column := Guiyom.Widget.Tester.retain_child_for_test (view.all, 1);
    first_row := Guiyom.Widget.Tester.retain_child_for_test (column.all, 1);
    second_row := Guiyom.Widget.Tester.retain_child_for_test (column.all, 2);

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 640, height => 480),
       title               => "Menu pointer stress");
    Guiyom.Widget.Window.Tester.arrange_for_test
      (window, (x => 0, y => 0, width => 640, height => 480));

    Guiyom.Widget.Window.Presentation.show_popup
      (window,
       popup => Guiyom.Widget.Widget_Access(view),
       x     => 20,
       y     => 20);
    view := null;

    stable_id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window);
    baseline_first_refs :=
      Guiyom.Widget.Tester.active_reference_count_for_test (first_row.all);
    baseline_second_refs :=
      Guiyom.Widget.Tester.active_reference_count_for_test (second_row.all);

    dispatch_motion (first_row);
    Clair.Test.Assertions.assert_true
      (reporter,
       hovered (first_row) and then not hovered (second_row) and then
       Guiyom.Widget.Tester.active_reference_count_for_test (first_row.all) =
         baseline_first_refs + 1 and then
       Guiyom.Widget.Tester.active_reference_count_for_test (second_row.all) =
         baseline_second_refs,
       "Window-routed popup pointer stress must begin with exactly one " &
       "Window-owned hover retain.");

    for iteration in 1 .. ITERATIONS loop
      if iteration mod 2 = 0 then
        dispatch_motion (first_row);
      else
        dispatch_motion (second_row);
      end if;

      if iteration mod CHECK_INTERVAL = 0 and then
         (not hovered (first_row) or else hovered (second_row) or else
          Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) /=
            stable_id or else
          Guiyom.Widget.Window.Tester.overlay_count_for_test (window) /=
            1 or else
          Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) /=
            1 or else
          Guiyom.Widget.Tester.active_reference_count_for_test
            (first_row.all) /= baseline_first_refs + 1 or else
          Guiyom.Widget.Tester.active_reference_count_for_test
            (second_row.all) /= baseline_second_refs)
      then
        raise Program_Error with
          "Menu_View pointer hover stress changed popup or retain authority";
      end if;
    end loop;

    dispatch_outside_motion;
    Clair.Test.Assertions.assert_true
      (reporter,
       not hovered (first_row) and then not hovered (second_row) and then
       Guiyom.Widget.Tester.active_reference_count_for_test (first_row.all) =
         baseline_first_refs and then
       Guiyom.Widget.Tester.active_reference_count_for_test (second_row.all) =
         baseline_second_refs and then
       Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) =
         stable_id,
       "100,000 Window-routed popup hover transitions must return row state " &
       "and liveness retains to baseline without rebuilding the popup.");

    Guiyom.Widget.Window.Presentation.hide_popup (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 0 and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 0,
       "Pointer hover stress teardown must return overlay storage " &
       "to baseline.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_menu_view_pointer_hot_path;

  procedure test_menu_view_keyboard_hot_path
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    root : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    first_menu : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    second_menu : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    view : Guiyom.Widget.Menu_View.Menu_View_Access := null;
    column : Guiyom.Widget.Widget_Access := null;
    first_row : Guiyom.Widget.Widget_Access := null;
    second_row : Guiyom.Widget.Widget_Access := null;
    session_initialized : Boolean := False;
    stable_id : Guiyom.Widget.Window.Presentation.Overlay_Id :=
      Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
    baseline_first_refs : Natural := 0;
    baseline_second_refs : Natural := 0;

    procedure cleanup is
    begin
      if not window.is_null then
        begin
          Guiyom.Widget.Window.Presentation.hide_popup (window);
        exception
          when others =>
            null;
        end;
      end if;

      release_hold (second_row);
      release_hold (first_row);
      release_hold (column);
      destroy_view (view);

      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;

      Guiyom.Menus.destroy (root);
      Guiyom.Menus.destroy (first_menu);
      Guiyom.Menus.destroy (second_menu);

      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    exception
      when others =>
        null;
    end cleanup;
  begin
    append_owned_submenu (root, "First", first_menu);
    append_owned_submenu (root, "Second", second_menu);

    view := Guiyom.Widget.Menu_View.create (root);
    Guiyom.Menus.destroy (root);

    column := Guiyom.Widget.Tester.retain_child_for_test (view.all, 1);
    first_row := Guiyom.Widget.Tester.retain_child_for_test (column.all, 1);
    second_row := Guiyom.Widget.Tester.retain_child_for_test (column.all, 2);

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 640, height => 480),
       title               => "Menu keyboard stress");
    Guiyom.Widget.Window.Tester.arrange_for_test
      (window, (x => 0, y => 0, width => 640, height => 480));

    Guiyom.Widget.Window.Presentation.show_popup
      (window,
       popup => Guiyom.Widget.Widget_Access(view),
       x     => 20,
       y     => 20);
    view := null;

    window.request_widget_focus (first_row);
    stable_id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window);
    baseline_first_refs :=
      Guiyom.Widget.Tester.active_reference_count_for_test (first_row.all);
    baseline_second_refs :=
      Guiyom.Widget.Tester.active_reference_count_for_test (second_row.all);

    for iteration in 1 .. ITERATIONS loop
      dispatch_key_press (window, Guiyom.Events.Standard_Down);

      if iteration mod CHECK_INTERVAL = 0 and then
         (Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) /=
            stable_id or else
          Guiyom.Widget.Window.Tester.overlay_count_for_test (window) /= 1 or else
          Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) /= 1)
      then
        raise Program_Error with
          "Menu_View keyboard stress changed popup authority";
      end if;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       first_row.is_focused and then not second_row.is_focused and then
       Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) =
         stable_id and then
       Guiyom.Widget.Tester.active_reference_count_for_test (first_row.all) =
         baseline_first_refs and then
       Guiyom.Widget.Tester.active_reference_count_for_test (second_row.all) =
         baseline_second_refs,
       "100,000 keyboard selection transitions must preserve exact focus, " &
       "popup identity, and row retain counts.");

    Guiyom.Widget.Window.Presentation.hide_popup (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 0 and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 0,
       "Menu_View stress teardown must return overlay storage to baseline.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_menu_view_keyboard_hot_path;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu Snapshot topology scan work is measured structurally",
       test_topology_scan_scaling'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu complete Action cycles return ownership to baseline",
       test_complete_action_cycles'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu_Bar 100,000-event hot paths remain bounded",
       test_menu_bar_hot_paths'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu_View 100,000 Window-routed hover transitions remain bounded",
       test_menu_view_pointer_hot_path'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu_View 100,000 keyboard transitions remain bounded",
       test_menu_view_keyboard_hot_path'access);
  end run;

end Tests.Menu_Interaction_Stress;

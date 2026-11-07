-- ============================================================================
-- tests-menu_presentation_lifetime.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Clair.Test.Assertions;
with Guiyom.Actions;
with Guiyom.Actions.Tester;
with Guiyom.Menus;
with Guiyom.Menus.Snapshots;
with Guiyom.Events;
with Guiyom.Render_Commands;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.Context_Menu;
with Guiyom.Widget.Focus;
with Guiyom.Widget.Menu_Bar;
with Guiyom.Widget.Menu_Item_View;
with Guiyom.Widget.Menu_Item_View.Tester;
with Guiyom.Widget.Menu_View;
with Guiyom.Widget.Menu_View.Construction;
with Guiyom.Widget.Menu_View.Tester;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Presentation;
with Guiyom.Widget.Window.Tester;
with System;
with System.Address_To_Access_Conversions;

package body Tests.Menu_Presentation_Lifetime is

  use type Guiyom.Coord;
  use type Guiyom.Color_RGBA;
  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Widget.Button.Button_Access;
  use type Guiyom.Widget.Listener_Id;
  use type Guiyom.Widget.Menu_View.Menu_View_Access;
  use type Guiyom.Widget.Window.Presentation.Overlay_Id;
  use type Guiyom.Actions.Action_Access;

  function has_focus_cue (target : Guiyom.Widget.Widget_Access)
  return Boolean
  is
    batch : Guiyom.Render_Commands.Batch;
    color : constant Guiyom.Color_RGBA := target.get_theme.palette.focus_ring;
    found : Boolean := False;
  begin
    target.draw (batch);
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Round_Rect and then
         command.rr_fill_color = Guiyom.COLOR_TRANSPARENT and then
         command.rr_border_color = color and then command.rr_border_width > 0
      then
        found := True;
      elsif command.action = Guiyom.Render_Commands.Round_Rect_Corners and then
        command.rrc_fill_color = Guiyom.COLOR_TRANSPARENT and then
        command.rrc_border_color = color and then command.rrc_border_width > 0
      then
        found := True;
      end if;
    end loop;
    Guiyom.Render_Commands.clear (batch);
    return found;
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      raise;
  end has_focus_cue;

  type Activation_Path is
    (Keyboard, Pointer, Pointer_Then_Keyboard, Keyboard_Then_Pointer);

  function pointer_activation (path : Activation_Path) return Boolean is
    (path in Pointer | Keyboard_Then_Pointer);

  procedure dispatch_native_focus
    (window : Guiyom.Widget.Window.Handle;
     active : Boolean)
  is
    event : aliased constant Guiyom.Events.Event :=
      (if active then (kind => Guiyom.Events.Focus_In, others => <>)
       else (kind => Guiyom.Events.Focus_Out, others => <>));
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, event.kind, event'access);
  end dispatch_native_focus;

  procedure dispatch_pointer_click
    (window : Guiyom.Widget.Window.Handle;
     x, y   : Guiyom.Coord)
  is
    press : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => x, y => y, which => Guiyom.Events.Left, others => <>),
       others => <>);
    release : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => x, y => y, which => Guiyom.Events.Left, others => <>),
       others => <>);
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, press.kind, press'access);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, release.kind, release'access);
  end dispatch_pointer_click;

  procedure click_header
    (window : Guiyom.Widget.Window.Handle;
     header : not null Guiyom.Widget.Widget_Access)
  is
    x, y : Guiyom.Coord;
  begin
    header.get_absolute_position (x, y);
    dispatch_pointer_click (window, x + 1, y + 1);
  end click_header;

  procedure click_first_action
    (window : in out Guiyom.Widget.Window.Handle;
     bar    : Guiyom.Widget.Menu_Bar.Menu_Bar_Access)
  is
    popup, view, column, item : Guiyom.Widget.Widget_Access := null;
    publication : Guiyom.Widget.Window.Presentation.Popup_Publication_State;
    x, y : Guiyom.Coord;

    procedure release_holds is
      procedure release_one (value : in out Guiyom.Widget.Widget_Access) is
      begin
        if value /= null then
          Guiyom.Widget.release_live (value);
          value := null;
        end if;
      end release_one;
    begin
      release_one (item);
      release_one (column);
      release_one (view);
      release_one (popup);
    end release_holds;
  begin
    Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
      (window, Guiyom.Widget.Widget_Access(bar), popup, publication);
    if popup = null or else not publication.is_current_owner then
      raise Program_Error with "Action click requires the Menu_Bar root";
    end if;
    view := Guiyom.Widget.Tester.retain_child_for_test (popup.all, 1);
    column := Guiyom.Widget.Tester.retain_child_for_test (view.all, 1);
    item := Guiyom.Widget.Tester.retain_child_for_test (column.all, 1);
    item.get_absolute_position (x, y);
    -- The event route, not an observation hold, must own callback lifetime.
    release_holds;
    dispatch_pointer_click (window, x + 1, y + 1);
  exception
    when others =>
      release_holds;
      raise;
  end click_first_action;

  type Callback_State is record
    execution_count : Natural := 0;
    destroy_count   : Natural := 0;
  end record;

  type Window_Handle_Access is access all Guiyom.Widget.Window.Handle;

  type Menu_Reentry_State is record
    callback_count       : Natural := 0;
    destroy_count        : Natural := 0;
    callback_action_refs : Natural := 0;
    old_chain_retired    : Boolean := False;
    callback_overlay_count : Natural := 0;
    callback_focus_restored : Boolean := False;
    callback_focus_visible : Boolean := False;
    callback_focus_cue     : Boolean := False;
    header                : Guiyom.Widget.Widget_Access := null;
    next_focus            : Guiyom.Widget.Widget_Access := null;
    window               : Window_Handle_Access := null;
    popup                : Guiyom.Widget.Menu_View.Menu_View_Access := null;
    action               : Guiyom.Actions.Action_Access := null;
    new_popup_id         : Guiyom.Widget.Window.Presentation.Overlay_Id :=
      Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
  end record;

  package Reentry_State_Conversions is new System.Address_To_Access_Conversions
    (Menu_Reentry_State);

  function reentry_state_address
    (state : access Menu_Reentry_State) return System.Address is
  begin
    return Reentry_State_Conversions.to_address
      (Reentry_State_Conversions.Object_Pointer'(state.all'unchecked_access));
  end reentry_state_address;

  procedure on_menu_reentry_execute (user_data : System.Address)
  is
    state : constant Reentry_State_Conversions.Object_Pointer :=
      Reentry_State_Conversions.to_pointer (user_data);
  begin
    state.callback_count := state.callback_count + 1;
    state.old_chain_retired :=
      state.window /= null and then
      Guiyom.Widget.Window.Tester.active_overlay_count_for_test
        (state.window.all) = 0
      and then
      Guiyom.Widget.Window.Tester.popup_chain_depth_for_test
        (state.window.all) = 0;
    state.callback_overlay_count :=
      Guiyom.Widget.Window.Tester.overlay_count_for_test (state.window.all);
    state.callback_focus_restored := state.header.is_focused;
    state.callback_focus_visible := state.header.is_focus_visible;
    state.callback_focus_cue := has_focus_cue (state.header);

    if state.action = null then
      raise Program_Error with
        "Menu reentry callback lost its executing Action observation hold";
    end if;
    state.callback_action_refs :=
      Guiyom.Actions.Tester.reference_count_for_test (state.action.all);

    if state.popup = null or else state.window = null then
      raise Program_Error with
        "Menu reentry callback requires a prepared popup and live Window";
    end if;

    Guiyom.Widget.Window.Presentation.show_popup
      (state.window.all,
       popup => Guiyom.Widget.Widget_Access(state.popup),
       x     => 72,
       y     => 72);
    state.popup := null;
    if state.next_focus /= null then
      state.window.all.request_widget_focus (state.next_focus);
    end if;
    state.new_popup_id :=
      Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (state.window.all);
  end on_menu_reentry_execute;

  procedure on_menu_reentry_destroy (user_data : System.Address)
  is
    state : constant Reentry_State_Conversions.Object_Pointer :=
      Reentry_State_Conversions.to_pointer (user_data);
  begin
    state.destroy_count := state.destroy_count + 1;
  end on_menu_reentry_destroy;

  type Callback_Boundary_Mode is
    (Raise_Callback_Failure, Destroy_Window_In_Callback);

  type Callback_Boundary_State is record
    mode                     : Callback_Boundary_Mode :=
      Raise_Callback_Failure;
    callback_count           : Natural := 0;
    destroy_count            : Natural := 0;
    callback_action_refs     : Natural := 0;
    post_destroy_action_refs : Natural := 0;
    old_chain_retired        : Boolean := False;
    callback_overlay_count   : Natural := 0;
    callback_focus_restored  : Boolean := False;
    callback_focus_visible   : Boolean := False;
    callback_focus_cue       : Boolean := False;
    header                   : Guiyom.Widget.Widget_Access := null;
    window_destroyed         : Boolean := False;
    window                   : Window_Handle_Access := null;
    action                   : Guiyom.Actions.Action_Access := null;
  end record;

  package Callback_Boundary_Conversions is new
    System.Address_To_Access_Conversions (Callback_Boundary_State);

  function callback_boundary_address
    (state : access Callback_Boundary_State) return System.Address is
  begin
    return Callback_Boundary_Conversions.to_address
      (Callback_Boundary_Conversions.Object_Pointer'
         (state.all'unchecked_access));
  end callback_boundary_address;

  procedure on_callback_boundary_execute (user_data : System.Address)
  is
    state : constant Callback_Boundary_Conversions.Object_Pointer :=
      Callback_Boundary_Conversions.to_pointer (user_data);
  begin
    state.callback_count := state.callback_count + 1;
    state.old_chain_retired :=
      state.window /= null and then
      Guiyom.Widget.Window.Tester.active_overlay_count_for_test
        (state.window.all) = 0
      and then
      Guiyom.Widget.Window.Tester.popup_chain_depth_for_test
        (state.window.all) = 0;
    state.callback_overlay_count :=
      Guiyom.Widget.Window.Tester.overlay_count_for_test (state.window.all);
    state.callback_focus_restored := state.header.is_focused;
    state.callback_focus_visible := state.header.is_focus_visible;
    state.callback_focus_cue := has_focus_cue (state.header);

    if state.action = null then
      raise Program_Error with
        "Menu callback-boundary test lost its Action observation hold";
    end if;
    state.callback_action_refs :=
      Guiyom.Actions.Tester.reference_count_for_test (state.action.all);

    case state.mode is
      when Raise_Callback_Failure =>
        raise Program_Error with
          "injected Menu Action callback failure";

      when Destroy_Window_In_Callback =>
        if state.window = null then
          raise Program_Error with
            "Menu callback-boundary test lost its Window handle";
        end if;
        Guiyom.Widget.Window.destroy (state.window.all);
        state.window_destroyed := state.window.all.is_null;
        state.post_destroy_action_refs :=
          Guiyom.Actions.Tester.reference_count_for_test (state.action.all);
    end case;
  end on_callback_boundary_execute;

  procedure on_callback_boundary_destroy (user_data : System.Address)
  is
    state : constant Callback_Boundary_Conversions.Object_Pointer :=
      Callback_Boundary_Conversions.to_pointer (user_data);
  begin
    state.destroy_count := state.destroy_count + 1;
  end on_callback_boundary_destroy;

  package State_Conversions is new System.Address_To_Access_Conversions
    (Callback_State);

  function to_address (state : access Callback_State) return System.Address is
  begin
    return State_Conversions.to_address
      (State_Conversions.Object_Pointer'(state.all'unchecked_access));
  end to_address;

  procedure on_execute (user_data : System.Address)
  is
    state : constant State_Conversions.Object_Pointer :=
      State_Conversions.to_pointer (user_data);
  begin
    state.execution_count := state.execution_count + 1;
  end on_execute;

  procedure on_destroy (user_data : System.Address)
  is
    state : constant State_Conversions.Object_Pointer :=
      State_Conversions.to_pointer (user_data);
  begin
    state.destroy_count := state.destroy_count + 1;
  end on_destroy;

  function create_action (state : access Callback_State)
  return Guiyom.Actions.Action_Access is
  begin
    return Guiyom.Actions.create
      (name       => "presentation-lifetime",
       callback   => on_execute'access,
       user_data  => to_address (state),
       destroy_cb => on_destroy'access);
  end create_action;

  procedure append_owned_action
    (model  : not null Guiyom.Menus.Menu_Model_Access;
     label  : String;
     action : in out Guiyom.Actions.Action_Access) is
  begin
    Guiyom.Menus.append_item (model.all, label, action);
    action := null;
  end append_owned_action;

  procedure append_owned_submenu
    (model   : not null Guiyom.Menus.Menu_Model_Access;
     label   : String;
     submenu : in out Guiyom.Menus.Menu_Model_Access) is
  begin
    Guiyom.Menus.append_submenu (model.all, label, submenu);
    submenu := null;
  end append_owned_submenu;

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

  procedure test_detached_flat_root_ownership
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state : aliased Callback_State;
    model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action : Guiyom.Actions.Action_Access := create_action (state'access);
    transferred : Guiyom.Actions.Action_Access := null;
    first, second : Guiyom.Widget.Menu_View.Menu_View_Access := null;
    procedure cleanup is
    begin
      destroy_view (first);
      destroy_view (second);
      Guiyom.Menus.destroy (model);
      Guiyom.Actions.release (transferred);
      Guiyom.Actions.release (action);
    exception when others => null; end cleanup;
  begin
    -- Keep an explicit observer distinct from the model's transferred owner.
    transferred := action;
    Guiyom.Actions.retain (transferred.all);
    append_owned_action (model, "Retained flat Action", transferred);
    Guiyom.Menus.append_separator (model.all);
    Guiyom.Actions.set_enabled (action.all, False);
    first := Guiyom.Widget.Menu_View.Construction.create_flat_root (model);
    second := Guiyom.Widget.Menu_View.Construction.create_flat_root (model);
    Guiyom.Menus.destroy (model);
    Guiyom.Actions.release (action);
    Clair.Test.Assertions.assert_true
      (reporter, first /= second and then state.destroy_count = 0 and then
       Guiyom.Widget.Menu_View.Tester.snapshot_length_for_test (first.all) = 2
       and then Guiyom.Widget.Menu_View.Tester.snapshot_length_for_test
         (second.all) = 2,
       "Detached flat roots independently retain Action/Separator snapshots after all source owners release.");
    destroy_view (first);
    Clair.Test.Assertions.assert_true
      (reporter, state.destroy_count = 0 and then
       Guiyom.Widget.Menu_View.Tester.snapshot_length_for_test (second.all) = 2,
       "Destroying one detached standalone root must not consume its sibling snapshot.");
    destroy_view (second);
    Clair.Test.Assertions.assert_true
      (reporter, state.destroy_count = 1 and then state.execution_count = 0,
       "Last detached root releases its Action exactly once without fabricating activation.");
    model := Guiyom.Menus.create;
    first := Guiyom.Widget.Menu_View.Construction.create_flat_root (model);
    Guiyom.Menus.destroy (model);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Menu_View.Tester.snapshot_length_for_test (first.all) = 0,
       "An empty standalone root needs no Window admission or fabricated row.");
    destroy_view (first);
  exception when others => cleanup; raise;
  end test_detached_flat_root_ownership;

  procedure test_detached_flat_root_rejection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state : aliased Callback_State;
    model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    submenu : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action : Guiyom.Actions.Action_Access := create_action (state'access);
    transferred : Guiyom.Actions.Action_Access := null;
    view : Guiyom.Widget.Menu_View.Menu_View_Access := null;
    baseline : Natural;
    procedure cleanup is
    begin
      destroy_view (view);
      Guiyom.Menus.destroy (model);
      Guiyom.Menus.destroy (submenu);
      Guiyom.Actions.release (transferred);
      Guiyom.Actions.release (action);
    exception when others => null; end cleanup;
  begin
    transferred := action;
    Guiyom.Actions.retain (transferred.all);
    append_owned_action (submenu, "Nested Action", transferred);
    append_owned_submenu (model, "Unsupported standalone cascade", submenu);
    baseline := Guiyom.Actions.Tester.reference_count_for_test (action.all);
    for iteration in 1 .. 3 loop
      declare
        rejected : Boolean := False;
      begin
        begin
          view := Guiyom.Widget.Menu_View.Construction.create_flat_root (model);
        exception
          when error : Constraint_Error =>
            rejected := Ada.Exceptions.Exception_Message (error) =
              "Menu_View: standalone cascades are unsupported";
        end;
        Clair.Test.Assertions.assert_true
          (reporter, rejected and then view = null and then
           state.destroy_count = 0 and then
           Guiyom.Actions.Tester.reference_count_for_test (action.all) = baseline,
           "Flat rejection preserves its original failure and source owners without leaking a temporary snapshot.");
      end;
    end loop;
    -- The rejected factory must not have mutated the source model. The normal
    -- embedded constructor still supports the same retained submenu tree.
    view := Guiyom.Widget.Menu_View.create (model);
    Guiyom.Menus.destroy (model);
    Guiyom.Actions.release (action);
    Clair.Test.Assertions.assert_true
      (reporter, state.destroy_count = 0 and then
       Guiyom.Widget.Menu_View.Tester.snapshot_length_for_test (view.all) = 2,
       "Rejected standalone construction leaves the nested source reusable by ordinary Menu_View.");
    destroy_view (view);
    Clair.Test.Assertions.assert_true
      (reporter, state.destroy_count = 1 and then state.execution_count = 0,
       "Rejected detached roots retain no Action owner after the successful consumer retires.");
  exception when others => cleanup; raise;
  end test_detached_flat_root_rejection;

  procedure test_menu_view_retains_model_actions
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state  : aliased Callback_State;
    model  : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action : Guiyom.Actions.Action_Access := create_action (state'access);
    view   : Guiyom.Widget.Menu_View.Menu_View_Access := null;

    procedure cleanup is
    begin
      destroy_view (view);
      Guiyom.Menus.destroy (model);
      Guiyom.Actions.release (action);
    exception
      when others =>
        null;
    end cleanup;
  begin
    append_owned_action (model, "Action", action);
    view := Guiyom.Widget.Menu_View.create (model);

    Guiyom.Menus.destroy (model);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.destroy_count = 0,
       "Menu_View must retain Action lifetime after its source Menu is destroyed.");

    declare
      container : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Tester.retain_child_for_test (view.all, 1);
      item : Guiyom.Widget.Widget_Access := null;
      press_event : aliased constant Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Mouse_Button_Press,
         button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>),
         others => <>);
      release_event : aliased constant Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Mouse_Button_Release,
         button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>),
         others => <>);
      key_press : aliased constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Key_Press,
         key =>
           (logical_key =>
              (standard => Guiyom.Events.Standard_Space, others => <>),
            others => <>),
         others => <>);
      key_release : aliased constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Key_Release,
         key =>
           (logical_key =>
              (standard => Guiyom.Events.Standard_Space, others => <>),
            others => <>),
         others => <>);
    begin
      item := Guiyom.Widget.Tester.retain_child_for_test (container.all, 1);
      Guiyom.Widget.release_live (container);
      container := null;

      item.dispatch_event
        (Guiyom.Events.Mouse_Button_Release, release_event'access);
      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         state.execution_count,
         0,
         "An unmatched Menu Action release must not execute the Action.");

      item.dispatch_event
        (Guiyom.Events.Mouse_Button_Press, press_event'access);
      item.dispatch_event
        (Guiyom.Events.Mouse_Button_Release, release_event'access);
      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         state.execution_count,
         1,
         "A matched pointer activation must execute through the semantic Menu item path exactly once.");

      for iteration in 1 .. 1_000 loop
        item.dispatch_event (Guiyom.Events.Key_Press, key_press'access);
      end loop;
      item.dispatch_event (Guiyom.Events.Key_Release, key_release'access);
      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         state.execution_count,
         2,
         "Repeated Space key presses followed by one release must execute one additional Menu Action.");

      Guiyom.Widget.release_live (item);
      item := null;
    exception
      when others =>
        if item /= null then
          Guiyom.Widget.release_live (item);
        end if;
        if container /= null then
          Guiyom.Widget.release_live (container);
        end if;
        raise;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       state.execution_count = 2 and then state.destroy_count = 0,
       "Pointer and keyboard Menu Action activation must share retained Snapshot lifetime after source teardown.");

    destroy_view (view);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.destroy_count = 1,
       "Destroying Menu_View must release its retained Menu snapshot exactly once.");
  exception
    when others =>
      cleanup;
      raise;
  end test_menu_view_retains_model_actions;

  procedure test_menu_view_copies_snapshot_lifetime
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state    : aliased Callback_State;
    model    : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action   : Guiyom.Actions.Action_Access := create_action (state'access);
    snapshot : Guiyom.Menus.Snapshots.Snapshot;
    view     : Guiyom.Widget.Menu_View.Menu_View_Access := null;

    procedure cleanup is
    begin
      destroy_view (view);
      begin
        Guiyom.Menus.Snapshots.clear (snapshot);
      exception
        when others =>
          null;
      end;
      Guiyom.Menus.destroy (model);
      Guiyom.Actions.release (action);
    exception
      when others =>
        null;
    end cleanup;
  begin
    append_owned_action (model, "Action", action);
    Guiyom.Menus.Snapshots.capture (snapshot, model);
    view := Guiyom.Widget.Menu_View.create (snapshot);

    Guiyom.Menus.Snapshots.clear (snapshot);
    Guiyom.Menus.destroy (model);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.destroy_count = 0,
       "Menu_View created from a Snapshot must own an independent Action hold.");

    destroy_view (view);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.destroy_count = 1,
       "The copied Menu_View Snapshot must release its final Action hold.");
  exception
    when others =>
      cleanup;
      raise;
  end test_menu_view_copies_snapshot_lifetime;

  procedure test_menu_view_preserves_separator_and_submenu
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state         : aliased Callback_State;
    root          : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    child         : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    nested_action : Guiyom.Actions.Action_Access := create_action (state'access);
    view          : Guiyom.Widget.Menu_View.Menu_View_Access := null;
    column        : Guiyom.Widget.Widget_Access := null;
    action_item   : Guiyom.Widget.Widget_Access := null;
    separator     : Guiyom.Widget.Widget_Access := null;
    submenu_item  : Guiyom.Widget.Widget_Access := null;
    press_event   : aliased constant Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Press,
       button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>),
       others => <>);
    submenu_rejected_without_window : Boolean := False;

    procedure release_children is
    begin
      if submenu_item /= null then
        Guiyom.Widget.release_live (submenu_item);
        submenu_item := null;
      end if;
      if separator /= null then
        Guiyom.Widget.release_live (separator);
        separator := null;
      end if;
      if action_item /= null then
        Guiyom.Widget.release_live (action_item);
        action_item := null;
      end if;
      if column /= null then
        Guiyom.Widget.release_live (column);
        column := null;
      end if;
    end release_children;

    procedure cleanup is
    begin
      release_children;
      destroy_view (view);
      Guiyom.Menus.destroy (root);
      Guiyom.Menus.destroy (child);
      Guiyom.Actions.release (nested_action);
    exception
      when others =>
        null;
    end cleanup;
  begin
    Guiyom.Menus.append_item (root.all, "Inert Action", null);
    Guiyom.Menus.append_separator (root.all);
    append_owned_action (child, "Nested Action", nested_action);
    append_owned_submenu (root, "Submenu", child);
    view := Guiyom.Widget.Menu_View.create (root);

    Guiyom.Menus.destroy (root);
    column := Guiyom.Widget.Tester.retain_child_for_test (view.all, 1);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.child_count_for_test (column.all) = 3,
       "Menu_View must preserve Action, Separator, and Submenu entries.");

    action_item := Guiyom.Widget.Tester.retain_child_for_test (column.all, 1);
    separator   := Guiyom.Widget.Tester.retain_child_for_test (column.all, 2);
    submenu_item := Guiyom.Widget.Tester.retain_child_for_test (column.all, 3);

    Clair.Test.Assertions.assert_true
      (reporter,
       action_item.all in Guiyom.Widget.Menu_Item_View.Object'class and then
       action_item.all.is_enabled and then
       action_item.all.is_hit_test_enabled and then
       not action_item.all.is_focusable and then
       not (separator.all in Guiyom.Widget.Menu_Item_View.Object'class) and then
       submenu_item.all in Guiyom.Widget.Menu_Item_View.Object'class,
       "Menu_View must keep activation-disabled Actions pointer-navigable " &
       "without making them activatable or keyboard-focusable, plus a non-interactive Separator " &
       "and a Submenu row.");

    begin
      submenu_item.dispatch_event
        (Guiyom.Events.Mouse_Button_Press, press_event'access);
      declare
        release_event : aliased constant Guiyom.Events.Event :=
          (kind   => Guiyom.Events.Mouse_Button_Release,
           button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>),
           others => <>);
      begin
        submenu_item.dispatch_event
          (Guiyom.Events.Mouse_Button_Release, release_event'access);
      end;
    exception
      when Program_Error =>
        submenu_rejected_without_window := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       submenu_rejected_without_window and then state.destroy_count = 0,
       "Submenu dispatch must reconstruct its retained Snapshot before requiring popup Window authority.");

    release_children;
    destroy_view (view);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.destroy_count = 1,
       "Destroying Menu_View must release nested Submenu Action lifetime exactly once.");
  exception
    when others =>
      cleanup;
      raise;
  end test_menu_view_preserves_separator_and_submenu;

  procedure test_submenu_publishes_window_popup
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state         : aliased Callback_State;
    session       : aliased Guiyom.Session.Context;
    window        : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    root          : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    child         : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    nested_action : Guiyom.Actions.Action_Access := create_action (state'access);
    view          : Guiyom.Widget.Menu_View.Menu_View_Access := null;
    column        : Guiyom.Widget.Widget_Access := null;
    submenu_item  : Guiyom.Widget.Widget_Access := null;
    session_initialized : Boolean := False;
    enter_press : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Enter, others => <>),
          others => <>),
       others => <>);
    enter_release : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Release,
       key =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Enter, others => <>),
          others => <>),
       others => <>);

    procedure finish is
    begin
      if not window.is_null then
        Guiyom.Widget.Window.Presentation.hide_popup (window);
      end if;
      if submenu_item /= null then
        Guiyom.Widget.release_live (submenu_item);
        submenu_item := null;
      end if;
      if column /= null then
        Guiyom.Widget.release_live (column);
        column := null;
      end if;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
        view := null;
      else
        destroy_view (view);
      end if;
      Guiyom.Menus.destroy (root);
      Guiyom.Menus.destroy (child);
      Guiyom.Actions.release (nested_action);
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end finish;

    procedure cleanup is
    begin
      finish;
    exception
      when others =>
        null;
    end cleanup;
  begin
    append_owned_action (child, "Nested Action", nested_action);
    append_owned_submenu (root, "Submenu", child);
    view := Guiyom.Widget.Menu_View.create (root);
    Guiyom.Menus.destroy (root);

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(640),
                    height => Guiyom.Extent(480)),
                 title               => "Menu submenu popup");
    Guiyom.Widget.Window.Tester.arrange_for_test
      (window, (x => 0, y => 0, width => 640, height => 480));
    window.add_child (Guiyom.Widget.Widget_Access(view));
    view.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.finite_limit (640)),
        vertical   => (minimum => 0, maximum => Guiyom.finite_limit (480))));
    declare
      size : constant Guiyom.Size := view.get_measure_result.preferred;
    begin
      view.arrange ((x => 24, y => 24, width => size.width, height => size.height));
    end;

    column := Guiyom.Widget.Tester.retain_child_for_test (view.all, 1);
    submenu_item := Guiyom.Widget.Tester.retain_child_for_test (column.all, 1);
    for iteration in 1 .. 1_000 loop
      submenu_item.dispatch_event
        (Guiyom.Events.Key_Press, enter_press'access);
    end loop;
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window),
       0,
       "Repeated Enter key presses must not publish a Submenu before semantic key release.");

    submenu_item.dispatch_event
      (Guiyom.Events.Key_Release, enter_release'access);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 1 and then
       Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) /=
         Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID and then
       Guiyom.Widget.Window.Tester.popup_owner_for_test (window) = submenu_item and then
       state.destroy_count = 0,
       "Submenu activation must publish one authoritative Window popup from retained Snapshot state.");

    Guiyom.Widget.Window.Presentation.hide_popup (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 0 and then
       state.destroy_count = 0,
       "Hiding the submenu popup must retire overlay authority without releasing the parent Menu_View snapshot.");

    finish;

    Clair.Test.Assertions.assert_true
      (reporter,
       state.destroy_count = 1,
       "Window/Menu_View teardown must release the retained nested Action exactly once.");
  exception
    when others =>
      cleanup;
      raise;
  end test_submenu_publishes_window_popup;

  procedure test_menu_view_keyboard_focus_navigation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state : aliased Callback_State;
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    root : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    submenu : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    first_action : Guiyom.Actions.Action_Access := create_action (state'access);
    disabled_action : Guiyom.Actions.Action_Access := create_action (state'access);
    last_action : Guiyom.Actions.Action_Access := create_action (state'access);
    view : Guiyom.Widget.Menu_View.Menu_View_Access := null;
    column : Guiyom.Widget.Widget_Access := null;
    first_row : Guiyom.Widget.Widget_Access := null;
    separator : Guiyom.Widget.Widget_Access := null;
    disabled_row : Guiyom.Widget.Widget_Access := null;
    submenu_row : Guiyom.Widget.Widget_Access := null;
    last_row : Guiyom.Widget.Widget_Access := null;
    foreign_scope : Guiyom.Widget.Button.Button_Access := null;
    session_initialized : Boolean := False;

    procedure release_hold (value : in out Guiyom.Widget.Widget_Access) is
    begin
      if value /= null then
        Guiyom.Widget.release_live (value);
        value := null;
      end if;
    end release_hold;

    procedure dispatch_navigation_key
      (key : Guiyom.Events.Standard_Key)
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
    end dispatch_navigation_key;

    procedure finalize_session is
    begin
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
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

      release_hold (last_row);
      release_hold (submenu_row);
      release_hold (disabled_row);
      release_hold (separator);
      release_hold (first_row);
      release_hold (column);

      if view /= null then
        destroy_view (view);
      end if;
      Guiyom.Widget.Button.destroy (foreign_scope);
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;

      Guiyom.Menus.destroy (root);
      Guiyom.Menus.destroy (submenu);
      Guiyom.Actions.release (first_action);
      Guiyom.Actions.release (disabled_action);
      Guiyom.Actions.release (last_action);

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
    Guiyom.Menus.append_separator (root.all);
    Guiyom.Actions.set_enabled (disabled_action.all, False);
    append_owned_action (root, "Disabled", disabled_action);
    append_owned_submenu (root, "Submenu", submenu);
    append_owned_action (root, "Last", last_action);

    view := Guiyom.Widget.Menu_View.create (root);
    Guiyom.Menus.destroy (root);

    column := Guiyom.Widget.Tester.retain_child_for_test (view.all, 1);
    first_row := Guiyom.Widget.Tester.retain_child_for_test (column.all, 1);
    separator := Guiyom.Widget.Tester.retain_child_for_test (column.all, 2);
    disabled_row := Guiyom.Widget.Tester.retain_child_for_test (column.all, 3);
    submenu_row := Guiyom.Widget.Tester.retain_child_for_test (column.all, 4);
    last_row := Guiyom.Widget.Tester.retain_child_for_test (column.all, 5);

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 640, height => 480),
       title               => "Menu keyboard focus navigation");
    Guiyom.Widget.Window.Tester.arrange_for_test
      (window, (x => 0, y => 0, width => 640, height => 480));

    Guiyom.Widget.Window.Presentation.show_popup
      (window,
       popup => Guiyom.Widget.Widget_Access(view),
       x     => 20,
       y     => 20);
    view := null;

    foreign_scope := Guiyom.Widget.Button.create ("Foreign focus scope");
    declare
      rejected : Boolean := False;
    begin
      begin
        Guiyom.Widget.Window.Presentation.advance_focus_within
          (window,
           Guiyom.Widget.Widget_Access(foreign_scope),
           Guiyom.Widget.Focus.Next);
      exception
        when Program_Error =>
          rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter,
         rejected and then not foreign_scope.is_focused,
         "Window scoped-focus forwarding must reject a Widget outside that Window LCBS boundary.");
    end;

    window.request_widget_focus (first_row);
    Clair.Test.Assertions.assert_true
      (reporter,
       first_row.is_focused and then
       not separator.is_focusable and then
       not disabled_row.is_focusable and then
       submenu_row.is_focusable and then
       last_row.is_focusable,
       "A Menu popup descendant must enter the existing Window focus authority while separator and disabled Action rows remain non-focusable.");

    window.request_widget_focus (disabled_row);
    Clair.Test.Assertions.assert_true
      (reporter,
       first_row.is_focused and then not disabled_row.is_focused,
       "Programmatic focus must not admit an activation-disabled Menu Action row.");

    Clair.Test.Assertions.assert_true
      (reporter, has_focus_cue (first_row) and then
       not has_focus_cue (separator) and then not has_focus_cue (disabled_row),
       "Keyboard Menu entry must paint only its eligible focused row.");
    dispatch_navigation_key (Guiyom.Events.Standard_Down);
    Clair.Test.Assertions.assert_true
      (reporter, has_focus_cue (submenu_row) and then
       not has_focus_cue (first_row),
       "Keyboard navigation must move the visible cue with semantic focus.");
    Clair.Test.Assertions.assert_true
      (reporter,
       submenu_row.is_focused and then
       not first_row.is_focused and then
       not disabled_row.is_focused,
       "Down must skip the separator and disabled Action and focus the next selectable Submenu row.");

    dispatch_navigation_key (Guiyom.Events.Standard_Down);
    Clair.Test.Assertions.assert_true
      (reporter,
       last_row.is_focused and then not submenu_row.is_focused,
       "Down must advance to the next selectable Action row.");

    dispatch_navigation_key (Guiyom.Events.Standard_Down);
    Clair.Test.Assertions.assert_true
      (reporter,
       first_row.is_focused and then not last_row.is_focused,
       "Down from the last selectable row must wrap to the first selectable row.");

    dispatch_navigation_key (Guiyom.Events.Standard_Up);
    Clair.Test.Assertions.assert_true
      (reporter,
       last_row.is_focused and then not first_row.is_focused,
       "Up from the first selectable row must wrap to the last selectable row.");

    dispatch_navigation_key (Guiyom.Events.Standard_Up);
    Clair.Test.Assertions.assert_true
      (reporter,
       submenu_row.is_focused and then not last_row.is_focused,
       "Up must skip disabled/separator rows while moving to the previous selectable row.");

    dispatch_navigation_key (Guiyom.Events.Standard_Home);
    Clair.Test.Assertions.assert_true
      (reporter,
       first_row.is_focused and then not submenu_row.is_focused,
       "Home must focus the first selectable direct Menu row.");

    dispatch_navigation_key (Guiyom.Events.Standard_End);
    Clair.Test.Assertions.assert_true
      (reporter,
       last_row.is_focused and then not first_row.is_focused,
       "End must focus the last selectable direct Menu row.");

    Clair.Test.Assertions.assert_true
      (reporter,
       state.execution_count = 0 and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 1,
       "Navigation keys must not activate Actions or publish child popups.");

    Guiyom.Widget.Window.Presentation.hide_popup (window);
    release_hold (last_row);
    release_hold (submenu_row);
    release_hold (disabled_row);
    release_hold (separator);
    release_hold (first_row);
    release_hold (column);
    Guiyom.Widget.Window.destroy (window);
    Guiyom.Widget.Button.destroy (foreign_scope);
    finalize_session;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       state.destroy_count,
       3,
       "Menu popup teardown after keyboard navigation must release all retained Actions exactly once.");
  exception
    when others =>
      cleanup;
      raise;
  end test_menu_view_keyboard_focus_navigation;

  procedure test_popup_focus_return_lifetime
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    return_button : Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Return target");
    popup_button : Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Popup target");
    foreign_button : Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Foreign return target");
    return_hold : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(return_button);
    popup_hold : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(popup_button);
    return_retained : Boolean := False;
    popup_retained : Boolean := False;
    session_initialized : Boolean := False;

    procedure dispatch_tab is
      event : aliased constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Key_Press,
         key =>
           (logical_key =>
              (standard => Guiyom.Events.Standard_Tab, others => <>),
            others => <>),
         others => <>);
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Key_Press, event'access);
    end dispatch_tab;

    procedure release_observation_hold
      (target   : in out Guiyom.Widget.Widget_Access;
       retained : in out Boolean)
    is
      value : Guiyom.Widget.Widget_Access := null;
    begin
      if not retained or else target = null then
        return;
      end if;

      value := target;
      target := null;
      retained := False;
      Guiyom.Widget.release_live (value);
    end release_observation_hold;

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

      release_observation_hold (popup_hold, popup_retained);
      release_observation_hold (return_hold, return_retained);

      Guiyom.Widget.Button.destroy (popup_button);
      Guiyom.Widget.Button.destroy (return_button);
      Guiyom.Widget.Button.destroy (foreign_button);

      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    exception
      when others =>
        null;
    end cleanup;
  begin
    return_retained := Guiyom.Widget.retain_live (return_hold);
    popup_retained := Guiyom.Widget.retain_live (popup_hold);
    Clair.Test.Assertions.assert_true
      (reporter,
       return_retained and then popup_retained,
       "Popup focus-return lifetime test must retain its observation handles.");

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 480, height => 320),
       title               => "Popup focus-return lifetime");
    window.add_child (Guiyom.Widget.Widget_Access(return_button));
    Guiyom.Widget.Window.Tester.arrange_for_test
      (window, (x => 0, y => 0, width => 480, height => 320));

    window.request_widget_focus (return_hold);
    Clair.Test.Assertions.assert_true
      (reporter,
       return_hold.is_focused,
       "The live invocation target must own Window focus before popup publication.");

    declare
      rejected : Boolean := False;
    begin
      begin
        Guiyom.Widget.Window.Presentation.show_popup
          (window,
           popup               => popup_hold,
           x                   => 24,
           y                   => 24,
           trap_tab            => True,
           restore_focus       => True,
           focus_return_target =>
             Guiyom.Widget.Widget_Access(foreign_button));
      exception
        when Program_Error =>
          rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter,
         rejected and then
         Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 0,
         "A foreign focus-return target must be rejected before popup publication.");
    end;

    Guiyom.Widget.Window.Presentation.show_popup
      (window,
       popup         => popup_hold,
       x             => 24,
       y             => 24,
       trap_tab      => True,
       restore_focus => True);
    popup_button := null;

    window.request_widget_focus (popup_hold);
    dispatch_tab;
    Clair.Test.Assertions.assert_true
      (reporter,
       popup_hold.is_focused and then not return_hold.is_focused,
       "A trapped one-item popup must keep Tab focus inside its popup scope.");

    Guiyom.Widget.Window.Presentation.hide_popup (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 0 and then
       return_hold.is_focused and then not popup_hold.is_focused,
       "Dismissal must restore the still-live focus target captured before popup publication.");

    release_observation_hold (popup_hold, popup_retained);

    popup_button := Guiyom.Widget.Button.create ("Dead-target popup");
    popup_hold := Guiyom.Widget.Widget_Access(popup_button);
    popup_retained := Guiyom.Widget.retain_live (popup_hold);
    Clair.Test.Assertions.assert_true
      (reporter,
       popup_retained,
       "Dead-target popup observation handle must be retained.");

    Guiyom.Widget.Window.Presentation.show_popup
      (window,
       popup         => popup_hold,
       x             => 28,
       y             => 28,
       trap_tab      => True,
       restore_focus => True);
    popup_button := null;
    window.request_widget_focus (popup_hold);

    Guiyom.Widget.Button.destroy (return_button);
    Clair.Test.Assertions.assert_true
      (reporter,
       return_button = null,
       "The invocation target must be logically retired while its return retain remains held.");

    Guiyom.Widget.Window.Presentation.hide_popup (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 0 and then
       not popup_hold.is_focused and then
       not return_hold.is_focused,
       "Dismissal with a dead invocation target must clear popup focus without reviving the stale target.");

    release_observation_hold (popup_hold, popup_retained);
    release_observation_hold (return_hold, return_retained);
    Guiyom.Widget.Button.destroy (foreign_button);
    Guiyom.Widget.Window.destroy (window);
    begin
      Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    exception
      when others =>
        session_initialized := False;
        raise;
    end;
  exception
    when others =>
      cleanup;
      raise;
  end test_popup_focus_return_lifetime;

  procedure test_menu_bar_retains_submenu_tree
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state  : aliased Callback_State;
    root   : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    child  : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action : Guiyom.Actions.Action_Access := create_action (state'access);
    bar    : Guiyom.Widget.Menu_Bar.Menu_Bar_Access := null;

    procedure cleanup is
    begin
      destroy_bar (bar);
      Guiyom.Menus.destroy (root);
      Guiyom.Menus.destroy (child);
      Guiyom.Actions.release (action);
    exception
      when others =>
        null;
    end cleanup;
  begin
    append_owned_action (child, "Nested", action);
    append_owned_submenu (root, "Menu", child);
    bar := Guiyom.Widget.Menu_Bar.create (root);

    Guiyom.Menus.destroy (root);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.destroy_count = 0,
       "Menu_Bar must retain its complete submenu Action tree independently.");

    declare
      row : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Tester.retain_child_for_test (bar.all, 1);
      header : Guiyom.Widget.Widget_Access := null;
      press_event : aliased constant Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Mouse_Button_Press,
         button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>),
         others => <>);
      no_window_rejected : Boolean := False;
    begin
      header := Guiyom.Widget.Tester.retain_child_for_test (row.all, 1);
      Guiyom.Widget.release_live (row);
      row := null;
      begin
        header.dispatch_event
          (Guiyom.Events.Mouse_Button_Press, press_event'access);
      exception
        when Program_Error =>
          no_window_rejected := True;
      end;
      Guiyom.Widget.release_live (header);
      header := null;

      Clair.Test.Assertions.assert_true
        (reporter,
         no_window_rejected and then state.destroy_count = 0,
         "Menu_Bar header must reconstruct popup content from retained Snapshot after model teardown.");
    exception
      when others =>
        if header /= null then
          Guiyom.Widget.release_live (header);
        end if;
        if row /= null then
          Guiyom.Widget.release_live (row);
        end if;
        raise;
    end;

    destroy_bar (bar);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.destroy_count = 1,
       "Destroying Menu_Bar must release its retained submenu snapshot.");
  exception
    when others =>
      cleanup;
      raise;
  end test_menu_bar_retains_submenu_tree;

  procedure test_menu_bar_active_root_interaction
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state : aliased Callback_State;
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    root : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    file_menu : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    edit_menu : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    file_action : Guiyom.Actions.Action_Access := create_action (state'access);
    edit_action : Guiyom.Actions.Action_Access := create_action (state'access);
    bar : Guiyom.Widget.Menu_Bar.Menu_Bar_Access := null;
    row : Guiyom.Widget.Widget_Access := null;
    file_header : Guiyom.Widget.Widget_Access := null;
    edit_header : Guiyom.Widget.Widget_Access := null;
    session_initialized : Boolean := False;

    function fail_focus_in
      (sender    : access Guiyom.Widget.Object'class;
       ev        : access constant Guiyom.Events.Event;
       user_data : System.Address) return Boolean
    is
      pragma Unreferenced (sender, ev, user_data);
    begin
      raise Program_Error with "injected Menu_Bar Focus_In failure";
      return False;
    end fail_focus_in;

    function header_open
      (header : not null Guiyom.Widget.Widget_Access) return Boolean is
    begin
      if header.all not in Guiyom.Widget.Menu_Item_View.Object'class then
        raise Program_Error with "Menu_Bar test header has invalid type";
      end if;

      return Guiyom.Widget.Menu_Item_View.Tester.is_open_for_test
        (Guiyom.Widget.Menu_Item_View.Object'class(header.all));
    end header_open;

    procedure header_point
      (header : not null Guiyom.Widget.Widget_Access;
       x      : out Guiyom.Coord;
       y      : out Guiyom.Coord)
    is
      abs_x : Guiyom.Coord;
      abs_y : Guiyom.Coord;
    begin
      header.get_absolute_position (abs_x, abs_y);
      x := abs_x + 1;
      y := abs_y + 1;
    end header_point;

    procedure dispatch_motion
      (x : Guiyom.Coord;
       y : Guiyom.Coord)
    is
      event : aliased constant Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Mouse_Motion,
         motion => (x => x, y => y),
         others => <>);
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Mouse_Motion, event'access);
    end dispatch_motion;

    procedure dispatch_press
      (x : Guiyom.Coord;
       y : Guiyom.Coord)
    is
      event : aliased constant Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Mouse_Button_Press,
         button => (x => x, y => y, which => Guiyom.Events.Left, others => <>),
         others => <>);
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Mouse_Button_Press, event'access);
    end dispatch_press;

    procedure dispatch_release
      (x : Guiyom.Coord;
       y : Guiyom.Coord)
    is
      event : aliased constant Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Mouse_Button_Release,
         button => (x => x, y => y, which => Guiyom.Events.Left, others => <>),
         others => <>);
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Mouse_Button_Release, event'access);
    end dispatch_release;

    procedure dispatch_key_press
      (key : Guiyom.Events.Standard_Key)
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
      (key : Guiyom.Events.Standard_Key)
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

    procedure retain_first_root_row
      (item : out Guiyom.Widget.Widget_Access)
    is
      popup  : Guiyom.Widget.Widget_Access := null;
      view   : Guiyom.Widget.Widget_Access := null;
      column : Guiyom.Widget.Widget_Access := null;
      publication :
        Guiyom.Widget.Window.Presentation.Popup_Publication_State;
    begin
      item := null;
      Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
        (window,
         Guiyom.Widget.Widget_Access(bar),
         popup,
         publication);
      if popup = null or else not publication.is_current_owner then
        raise Program_Error with
          "Menu_Bar keyboard test requires an active root popup";
      end if;

      view := Guiyom.Widget.Tester.retain_child_for_test (popup.all, 1);
      column := Guiyom.Widget.Tester.retain_child_for_test (view.all, 1);
      item := Guiyom.Widget.Tester.retain_child_for_test (column.all, 1);

      Guiyom.Widget.release_live (column);
      column := null;
      Guiyom.Widget.release_live (view);
      view := null;
      Guiyom.Widget.release_live (popup);
      popup := null;
    exception
      when others =>
        if column /= null then
          Guiyom.Widget.release_live (column);
        end if;
        if view /= null then
          Guiyom.Widget.release_live (view);
        end if;
        if popup /= null then
          Guiyom.Widget.release_live (popup);
        end if;
        if item /= null then
          Guiyom.Widget.release_live (item);
          item := null;
        end if;
        raise;
    end retain_first_root_row;

    procedure click_header
      (header : not null Guiyom.Widget.Widget_Access)
    is
      x : Guiyom.Coord;
      y : Guiyom.Coord;
    begin
      header_point (header, x, y);
      dispatch_press (x, y);
      dispatch_release (x, y);
    end click_header;

    procedure move_to_header
      (header : not null Guiyom.Widget.Widget_Access)
    is
      x : Guiyom.Coord;
      y : Guiyom.Coord;
    begin
      header_point (header, x, y);
      dispatch_motion (x, y);
    end move_to_header;

    procedure release_headers is
    begin
      if file_header /= null then
        Guiyom.Widget.release_live (file_header);
        file_header := null;
      end if;
      if edit_header /= null then
        Guiyom.Widget.release_live (edit_header);
        edit_header := null;
      end if;
      if row /= null then
        Guiyom.Widget.release_live (row);
        row := null;
      end if;
    end release_headers;

    procedure cleanup is
    begin
      release_headers;
      destroy_bar (bar);
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      Guiyom.Menus.destroy (root);
      Guiyom.Menus.destroy (file_menu);
      Guiyom.Menus.destroy (edit_menu);
      Guiyom.Actions.release (file_action);
      Guiyom.Actions.release (edit_action);
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    exception
      when others =>
        null;
    end cleanup;

    file_x : Guiyom.Coord;
    file_y : Guiyom.Coord;
    edit_x : Guiyom.Coord;
    edit_y : Guiyom.Coord;
    first_id : Guiyom.Widget.Window.Presentation.Overlay_Id :=
      Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
    switched_id : Guiyom.Widget.Window.Presentation.Overlay_Id :=
      Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
    stable_id : Guiyom.Widget.Window.Presentation.Overlay_Id :=
      Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
    rejected : Boolean := False;
  begin
    append_owned_action (file_menu, "Open", file_action);
    append_owned_action (edit_menu, "Copy", edit_action);
    append_owned_submenu (root, "File", file_menu);
    append_owned_submenu (root, "Edit", edit_menu);

    bar := Guiyom.Widget.Menu_Bar.create (root);
    Guiyom.Menus.destroy (root);

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 640, height => 480),
       title               => "Menu active-root interaction");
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
        ((x => 0, y => 0, width => 640, height => Guiyom.Coord(size.height)));
    end;

    row := Guiyom.Widget.Tester.retain_child_for_test (bar.all, 1);
    file_header := Guiyom.Widget.Tester.retain_child_for_test (row.all, 1);
    edit_header := Guiyom.Widget.Tester.retain_child_for_test (row.all, 2);
    Guiyom.Widget.release_live (row);
    row := null;
    header_point (file_header, file_x, file_y);
    header_point (edit_header, edit_x, edit_y);

    move_to_header (file_header);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 0 and then
       not header_open (file_header) and then
       not header_open (edit_header),
       "Ordinary Menu_Bar hover must not open a root menu.");

    click_header (file_header);
    first_id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       first_id /= Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 1 and then
       Guiyom.Widget.Window.Tester.popup_owner_for_test (window) =
         Guiyom.Widget.Widget_Access(bar) and then
       header_open (file_header) and then
       not header_open (edit_header),
       "Clicking a Menu_Bar header must publish one root popup owned by the bar and keep the header visibly open.");

    move_to_header (edit_header);
    switched_id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       switched_id /= first_id and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 1 and then
       not header_open (file_header) and then
       header_open (edit_header),
       "Active Menu_Bar hover must switch directly to the sibling root.");

    stable_id := switched_id;
    for iteration in 1 .. 1_000 loop
      dispatch_motion (edit_x, edit_y);
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) = stable_id and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 1,
       "Equivalent active-header motion must be an O(1) semantic no-op without popup reconstruction.");

    dispatch_motion
      (edit_x, edit_y + edit_header.get_height + 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) = stable_id and then
       header_open (edit_header),
       "Moving from an active header into its popup must preserve the open-header presentation.");

    click_header (edit_header);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 0 and then
       not header_open (edit_header),
       "Clicking the active Menu_Bar header must dismiss its root popup.");

    click_header (file_header);
    first_id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window);
    click_header (edit_header);
    switched_id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       switched_id /= first_id and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 1 and then
       not header_open (file_header) and then
       header_open (edit_header),
       "One sibling click while a root is active must switch the popup in the same gesture.");

    declare
      focused_row : Guiyom.Widget.Widget_Access := null;
    begin
      retain_first_root_row (focused_row);
      window.request_widget_focus (focused_row);
      Clair.Test.Assertions.assert_true
        (reporter,
         focused_row.is_focused,
         "Pointer-dismissal convergence test must begin with focus inside the active root popup.");

      dispatch_press (630, 470);
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 0 and then
         not header_open (edit_header) and then
         edit_header.is_focused and then edit_header.is_focus_visible and then
         has_focus_cue (edit_header) and then not focused_row.is_focused,
         "An outside press must dismiss the active root and restore focus to the live Menu_Bar invocation header.");

      Guiyom.Widget.release_live (focused_row);
      focused_row := null;
    exception
      when others =>
        if focused_row /= null then
          Guiyom.Widget.release_live (focused_row);
        end if;
        raise;
    end;

    click_header (file_header);
    declare
      cancel_row : Guiyom.Widget.Widget_Access := null;
      x, y : Guiyom.Coord;
    begin
      retain_first_root_row (cancel_row);
      cancel_row.get_absolute_position (x, y);
      Guiyom.Widget.release_live (cancel_row);
      cancel_row := null;
      dispatch_press (x + 1, y + 1);
    end;
    dispatch_key_press (Guiyom.Events.Standard_Escape);
    Clair.Test.Assertions.assert_true
      (reporter, file_header.is_focused and then
       not file_header.is_focus_visible and then
       not has_focus_cue (file_header) and then
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 0,
       "Escape cancellation preserves pointer-hidden invocation intent.");

    window.request_widget_focus (file_header);
    Clair.Test.Assertions.assert_true
      (reporter,
       file_header.is_focused and then not edit_header.is_focused,
       "Keyboard Menu_Bar entry must begin from the existing Window focus authority.");
    Clair.Test.Assertions.assert_true
      (reporter, has_focus_cue (file_header) and then
       not has_focus_cue (edit_header),
       "A closed keyboard-focused Menu header must have a visible cue.");

    dispatch_key_press (Guiyom.Events.Standard_Enter);
    dispatch_key_release (Guiyom.Events.Standard_Enter);
    first_id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       first_id /= Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 1 and then
       header_open (file_header) and then
       not header_open (edit_header) and then
       file_header.is_focused,
       "Enter on a focused Menu_Bar header must open that root without inventing a second current-item authority.");

    stable_id := first_id;
    for iteration in 1 .. 1_000 loop
      dispatch_key_press (Guiyom.Events.Standard_Enter);
    end loop;
    dispatch_key_release (Guiyom.Events.Standard_Enter);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) = stable_id and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 1 and then
       header_open (file_header),
       "Repeated Enter presses before one release must preserve the already-open root popup exactly once.");

    dispatch_key_press (Guiyom.Events.Standard_Right);
    switched_id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       switched_id /= stable_id and then
       not header_open (file_header) and then
       header_open (edit_header) and then
       not file_header.is_focused and then
       edit_header.is_focused,
       "Right must switch the active root and Window focus to the next enabled Menu_Bar header.");

    dispatch_key_press (Guiyom.Events.Standard_Right);
    first_id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       first_id /= switched_id and then
       header_open (file_header) and then
       not header_open (edit_header) and then
       file_header.is_focused,
       "Right from the last enabled Menu_Bar header must wrap to the first root.");

    edit_header.set_enabled (False);
    stable_id := first_id;
    dispatch_key_press (Guiyom.Events.Standard_Right);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) = stable_id and then
       header_open (file_header) and then
       file_header.is_focused and then
       not edit_header.is_focused,
       "Root keyboard traversal must skip a disabled sibling and keep a sole eligible root stable.");
    edit_header.set_enabled (True);

    dispatch_key_press (Guiyom.Events.Standard_Left);
    switched_id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       switched_id /= stable_id and then
       not header_open (file_header) and then
       header_open (edit_header) and then
       edit_header.is_focused,
       "Left from the first root must wrap to the last enabled Menu_Bar header.");

    stable_id := switched_id;
    dispatch_key_press (Guiyom.Events.Standard_Down);
    declare
      first_row : Guiyom.Widget.Widget_Access := null;
    begin
      retain_first_root_row (first_row);
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) = stable_id and then
         first_row.is_focused and then
         not edit_header.is_focused,
         "Down on an open Menu_Bar header must preserve the root popup and focus its first selectable row.");
      Guiyom.Widget.release_live (first_row);
    exception
      when others =>
        if first_row /= null then
          Guiyom.Widget.release_live (first_row);
        end if;
        raise;
    end;

    Guiyom.Widget.Window.Presentation.hide_popup (window);
    window.request_widget_focus (file_header);
    dispatch_key_press (Guiyom.Events.Standard_Space);
    dispatch_key_release (Guiyom.Events.Standard_Space);
    stable_id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       stable_id /= Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID and then
       header_open (file_header) and then
       file_header.is_focused,
       "Space on a focused Menu_Bar header must open the root through the same keyboard semantic path.");

    -- Base-tree and popup motion now share the Window hover authority. Re-enter
    -- the authoritative File header first so this pointer-switch check still
    -- observes a real sibling Mouse_Enter transition after keyboard activity.
    move_to_header (file_header);
    move_to_header (edit_header);
    switched_id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       switched_id /= stable_id and then
       header_open (edit_header) and then
       not header_open (file_header),
       "Pointer hot switching must replace the authoritative root popup.");
    Clair.Test.Assertions.assert_true
      (reporter,
       file_header.is_focused and then not edit_header.is_focused,
       "Pointer hot switching must not silently replace Window keyboard focus.");

    dispatch_key_press (Guiyom.Events.Standard_Enter);
    dispatch_key_release (Guiyom.Events.Standard_Enter);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) = switched_id and then
       header_open (edit_header) and then
       not header_open (file_header) and then
       file_header.is_focused,
       "Enter after pointer root switching must follow authoritative active-root state rather than reopen a stale focused header.");

    dispatch_key_press (Guiyom.Events.Standard_Right);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) /= switched_id and then
       header_open (file_header) and then
       not header_open (edit_header) and then
       file_header.is_focused,
       "Keyboard root movement after pointer switching must advance from the authoritative active root, not stale focused-header state.");

    declare
      old_popup_row : Guiyom.Widget.Widget_Access := null;
      old_root_id   : constant Guiyom.Widget.Window.Presentation.Overlay_Id :=
        Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window);
    begin
      -- Establish a real Mouse_Enter edge after the preceding keyboard switch,
      -- then put Window focus inside the old root before hot-switching.
      move_to_header (file_header);
      retain_first_root_row (old_popup_row);
      window.request_widget_focus (old_popup_row);
      move_to_header (edit_header);

      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) /=
           old_root_id and then
         header_open (edit_header) and then
         not header_open (file_header) and then
         edit_header.is_focused and then
         not edit_header.is_focus_visible and then
         not old_popup_row.is_focused,
         "Pointer hot switching from focused old-popup content must commit the new root and transfer semantic focus without inventing keyboard-visible focus.");

      Guiyom.Widget.release_live (old_popup_row);
      old_popup_row := null;
    exception
      when others =>
        if old_popup_row /= null then
          Guiyom.Widget.release_live (old_popup_row);
        end if;
        raise;
    end;

    move_to_header (file_header);
    move_to_header (edit_header);
    stable_id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window);
    dispatch_key_press (Guiyom.Events.Standard_Down);
    declare
      first_row : Guiyom.Widget.Widget_Access := null;
    begin
      retain_first_root_row (first_row);
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) = stable_id and then
         header_open (edit_header) and then
         first_row.is_focused,
         "Down after pointer root switching must enter the authoritative active root instead of reopening the stale focused header.");
      Guiyom.Widget.release_live (first_row);
    exception
      when others =>
        if first_row /= null then
          Guiyom.Widget.release_live (first_row);
        end if;
        raise;
    end;

    Guiyom.Widget.Window.Presentation.hide_popup (window);

    declare
      old_finalize_count : aliased Natural := 0;
      old_reclaim_count  : aliased Natural := 0;
      old_widget         : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Tester.create_finalize_rejecting_reclaim_probe
          (old_finalize_count'access, old_reclaim_count'access);
      press_event : aliased constant Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Mouse_Button_Press,
         button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>),
         others => <>);
      release_event : aliased constant Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Mouse_Button_Release,
         button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>),
         others => <>);
      published_failure : Boolean := False;
    begin
      Guiyom.Widget.Window.Presentation.show_popup
        (window, popup => old_widget, x => 10, y => 10);
      old_widget := null;

      begin
        -- Dispatch directly to the semantic header path so the intentionally
        -- unrelated ownerless old popup is replaced rather than first closed
        -- by outside-press routing. Its injected finalizer fails only after
        -- the new Menu_Bar popup publication has linearized.
        file_header.dispatch_event
          (Guiyom.Events.Mouse_Button_Press, press_event'access);
      exception
        when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
          published_failure := True;
      end;
      file_header.dispatch_event
        (Guiyom.Events.Mouse_Button_Release, release_event'access);

      Clair.Test.Assertions.assert_true
        (reporter,
         published_failure and then
         Guiyom.Widget.Window.Tester.popup_owner_for_test (window) =
           Guiyom.Widget.Widget_Access(bar) and then
         Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 1 and then
         header_open (file_header) and then
         old_finalize_count = 1 and then
         old_reclaim_count = 0,
         "Menu_Bar post-publication failure must preserve transferred popup authority, open-header state, and the failed old-popup reclamation obligation.");

      Guiyom.Widget.Window.Presentation.hide_popup (window);
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 0 and then
         not header_open (file_header),
         "A later Menu_Bar popup retirement must close the transferred popup without stale header state.");
      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         old_finalize_count,
         1,
         "Later Menu_Bar popup retirement must not repeat logical finalization of the failed old popup; physical reclamation remains owned by the existing deferred Widget/Session reclaim path.");
    exception
      when others =>
        if old_widget /= null then
          Guiyom.Widget.destroy (old_widget);
        end if;
        raise;
    end;

    click_header (edit_header);
    window.request_widget_focus (edit_header);
    stable_id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window);
    declare
      listener_id : Guiyom.Widget.Listener_Id :=
        file_header.add_listener
          (Guiyom.Events.Focus_In,
           fail_focus_in'unrestricted_access);
      committed_failure : Boolean := False;
    begin
      begin
        dispatch_key_press (Guiyom.Events.Standard_Right);
      exception
        when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
          committed_failure := True;
      end;
      file_header.remove_listener (Guiyom.Events.Focus_In, listener_id);
      listener_id := Guiyom.Widget.NULL_LISTENER_ID;

      Clair.Test.Assertions.assert_true
        (reporter,
         committed_failure and then
         Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) /=
           stable_id and then
         header_open (file_header) and then
         not header_open (edit_header) and then
         file_header.is_focused and then
         not edit_header.is_focused,
         "A Focus_In failure after root publication must report committed-popup failure while preserving the newer root and committed Window focus.");
    exception
      when others =>
        if listener_id /= Guiyom.Widget.NULL_LISTENER_ID then
          file_header.remove_listener (Guiyom.Events.Focus_In, listener_id);
        end if;
        raise;
    end;
    Guiyom.Widget.Window.Presentation.hide_popup (window);

    click_header (edit_header);
    window.request_widget_focus (edit_header);
    stable_id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window);
    Guiyom.Widget.Window.Tester.set_next_overlay_id_for_test
      (window, Guiyom.Widget.Window.Presentation.Overlay_Id'last);
    begin
      dispatch_key_press (Guiyom.Events.Standard_Right);
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then
       Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) = stable_id and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 1 and then
       not header_open (file_header) and then
       header_open (edit_header) and then
       edit_header.is_focused and then
       not file_header.is_focused,
       "Pre-publication keyboard root-switch failure must preserve the authoritative old root and old Window focus together.");

    -- Destroying the Menu_Bar while its root popup is still active exercises
    -- the reentrant retirement path: the Window owns the popup while the popup
    -- independently pins its header storage.
    destroy_bar (bar);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 0 and then
       state.destroy_count = 2,
       "Menu_Bar teardown must retire its root popup and release both retained menu Actions exactly once.");

    release_headers;
    Guiyom.Widget.Window.destroy (window);
    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
  exception
    when others =>
      cleanup;
      raise;
  end test_menu_bar_active_root_interaction;

  procedure test_menu_cascade_interaction
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state : aliased Callback_State;
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    root : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    file_menu : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    recent_menu : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    projects_menu : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    other_menu : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    edit_menu : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    project_action : Guiyom.Actions.Action_Access := create_action (state'access);
    recent_action : Guiyom.Actions.Action_Access := create_action (state'access);
    other_action : Guiyom.Actions.Action_Access := create_action (state'access);
    bar : Guiyom.Widget.Menu_Bar.Menu_Bar_Access := null;
    bar_row : Guiyom.Widget.Widget_Access := null;
    header : Guiyom.Widget.Widget_Access := null;
    edit_header : Guiyom.Widget.Widget_Access := null;
    root_popup : Guiyom.Widget.Widget_Access := null;
    root_view : Guiyom.Widget.Widget_Access := null;
    recent_row : Guiyom.Widget.Widget_Access := null;
    other_row : Guiyom.Widget.Widget_Access := null;
    recent_popup : Guiyom.Widget.Widget_Access := null;
    projects_row : Guiyom.Widget.Widget_Access := null;
    recent_action_row : Guiyom.Widget.Widget_Access := null;
    projects_popup : Guiyom.Widget.Widget_Access := null;
    project_action_row : Guiyom.Widget.Widget_Access := null;
    other_popup : Guiyom.Widget.Widget_Access := null;
    other_action_row : Guiyom.Widget.Widget_Access := null;
    session_initialized : Boolean := False;
    popup_state : Guiyom.Widget.Window.Presentation.Popup_Publication_State;

    procedure release_hold (value : in out Guiyom.Widget.Widget_Access) is
    begin
      if value /= null then
        Guiyom.Widget.release_live (value);
        value := null;
      end if;
    end release_hold;

    function retain_direct_item
      (view  : not null Guiyom.Widget.Widget_Access;
       index : Positive) return Guiyom.Widget.Widget_Access
    is
      column : Guiyom.Widget.Widget_Access := null;
      item   : Guiyom.Widget.Widget_Access := null;
    begin
      column := Guiyom.Widget.Tester.retain_child_for_test (view.all, 1);
      begin
        item := Guiyom.Widget.Tester.retain_child_for_test (column.all, index);
      exception
        when others =>
          Guiyom.Widget.release_live (column);
          raise;
      end;
      Guiyom.Widget.release_live (column);
      return item;
    end retain_direct_item;

    procedure dispatch_enter (item : not null Guiyom.Widget.Widget_Access)
    is
      event : aliased constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Enter, others => <>);
    begin
      item.dispatch_event (Guiyom.Events.Mouse_Enter, event'access);
    end dispatch_enter;

    procedure dispatch_press (item : not null Guiyom.Widget.Widget_Access)
    is
      event : aliased constant Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Mouse_Button_Press,
         button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>),
         others => <>);
    begin
      item.dispatch_event (Guiyom.Events.Mouse_Button_Press, event'access);
    end dispatch_press;

    procedure dispatch_release (item : not null Guiyom.Widget.Widget_Access)
    is
      event : aliased constant Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Mouse_Button_Release,
         button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>),
         others => <>);
    begin
      item.dispatch_event (Guiyom.Events.Mouse_Button_Release, event'access);
    end dispatch_release;

    procedure window_point
      (item : not null Guiyom.Widget.Widget_Access;
       x    : out Guiyom.Coord;
       y    : out Guiyom.Coord)
    is
      abs_x : Guiyom.Coord;
      abs_y : Guiyom.Coord;
    begin
      item.get_absolute_position (abs_x, abs_y);
      x := abs_x + 1;
      y := abs_y + 1;
    end window_point;

    procedure dispatch_window_motion
      (item : not null Guiyom.Widget.Widget_Access)
    is
      x : Guiyom.Coord;
      y : Guiyom.Coord;
      event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Motion,
         motion => (x => 0, y => 0),
         others => <>);
    begin
      window_point (item, x, y);
      event.motion := (x => x, y => y);
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Mouse_Motion, event'access);
    end dispatch_window_motion;

    procedure dispatch_window_click
      (item : not null Guiyom.Widget.Widget_Access)
    is
      x : Guiyom.Coord;
      y : Guiyom.Coord;
      press : aliased Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Mouse_Button_Press,
         button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>),
         others => <>);
      release : aliased Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Mouse_Button_Release,
         button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>),
         others => <>);
    begin
      window_point (item, x, y);
      press.button := (x => x, y => y, which => Guiyom.Events.Left, others => <>);
      release.button := (x => x, y => y, which => Guiyom.Events.Left, others => <>);
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Mouse_Button_Press, press'access);
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Mouse_Button_Release, release'access);
    end dispatch_window_click;

    procedure dispatch_window_key_press
      (key   : Guiyom.Events.Standard_Key;
       shift : Boolean := False)
    is
      event : aliased constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Key_Press,
         key =>
           (logical_key => (standard => key, others => <>),
            modifiers =>
              (standard_known => Guiyom.Events.STANDARD_MOD_SHIFT,
               standard_active =>
                 (if shift then Guiyom.Events.STANDARD_MOD_SHIFT else 0),
               others => <>),
            others => <>),
         others => <>);
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Key_Press, event'access);
    end dispatch_window_key_press;

    function item_open
      (item : not null Guiyom.Widget.Widget_Access) return Boolean is
    begin
      if item.all not in Guiyom.Widget.Menu_Item_View.Object'class then
        raise Program_Error with "Menu cascade test item has invalid type";
      end if;
      return Guiyom.Widget.Menu_Item_View.Tester.is_open_for_test
        (Guiyom.Widget.Menu_Item_View.Object'class(item.all));
    end item_open;

    procedure cleanup is
    begin
      release_hold (other_action_row);
      release_hold (other_popup);
      release_hold (projects_popup);
      release_hold (project_action_row);
      release_hold (recent_action_row);
      release_hold (projects_row);
      release_hold (recent_popup);
      release_hold (other_row);
      release_hold (recent_row);
      release_hold (root_view);
      release_hold (root_popup);
      release_hold (edit_header);
      release_hold (header);
      release_hold (bar_row);
      destroy_bar (bar);
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      Guiyom.Menus.destroy (root);
      Guiyom.Menus.destroy (file_menu);
      Guiyom.Menus.destroy (recent_menu);
      Guiyom.Menus.destroy (projects_menu);
      Guiyom.Menus.destroy (other_menu);
      Guiyom.Menus.destroy (edit_menu);
      Guiyom.Actions.release (project_action);
      Guiyom.Actions.release (recent_action);
      Guiyom.Actions.release (other_action);
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    exception
      when others =>
        null;
    end cleanup;

    root_id : Guiyom.Widget.Window.Presentation.Overlay_Id :=
      Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
    projects_id : Guiyom.Widget.Window.Presentation.Overlay_Id :=
      Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
  begin
    append_owned_action (projects_menu, "Open Project", project_action);
    append_owned_submenu (recent_menu, "Projects", projects_menu);
    Guiyom.Actions.set_enabled (recent_action.all, False);
    append_owned_action (recent_menu, "Recent Action", recent_action);
    append_owned_action (other_menu, "Other Action", other_action);
    append_owned_submenu (file_menu, "Recent", recent_menu);
    append_owned_submenu (file_menu, "Other", other_menu);
    append_owned_submenu (root, "File", file_menu);
    append_owned_submenu (root, "Edit", edit_menu);

    bar := Guiyom.Widget.Menu_Bar.create (root);
    Guiyom.Menus.destroy (root);

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 800, height => 600),
       title               => "Menu Cascade Interaction");
    Guiyom.Widget.Window.Tester.arrange_for_test
      (window, (x => 0, y => 0, width => 800, height => 600));
    window.add_child (Guiyom.Widget.Widget_Access(bar));

    bar.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.finite_limit (800)),
        vertical   => (minimum => 0, maximum => Guiyom.finite_limit (600))));
    declare
      size : constant Guiyom.Size := bar.get_measure_result.preferred;
    begin
      bar.arrange
        ((x => 0, y => 0, width => 800, height => Guiyom.Coord(size.height)));
    end;

    bar_row := Guiyom.Widget.Tester.retain_child_for_test (bar.all, 1);
    header := Guiyom.Widget.Tester.retain_child_for_test (bar_row.all, 1);
    edit_header := Guiyom.Widget.Tester.retain_child_for_test (bar_row.all, 2);
    release_hold (bar_row);
    dispatch_press (header);

    Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
      (window, Guiyom.Widget.Widget_Access(bar), root_popup, popup_state);
    root_id := Guiyom.Widget.Window.Tester.popup_overlay_id_at_depth_for_test
      (window, 1);
    root_view := Guiyom.Widget.Tester.retain_child_for_test (root_popup.all, 1);
    recent_row := retain_direct_item (root_view, 1);
    other_row := retain_direct_item (root_view, 2);

    -- Exercise the production Window/overlay pointer route rather than
    -- injecting Mouse_Enter directly into the row. This reproduces the native
    -- demo path where popup-row hover must be synthesized by Window routing.
    dispatch_window_motion (recent_row);
    Guiyom.Widget.Window.Presentation.retain_child_popup
      (window, root_popup, recent_popup);
    Clair.Test.Assertions.assert_true
      (reporter,
       popup_state.is_current_owner and then recent_popup /= null and then
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) =
         2 and then
       Guiyom.Widget.Window.Tester.popup_overlay_id_at_depth_for_test
         (window, 1) = root_id and then
       Guiyom.Widget.Menu_Item_View.Object'class
         (recent_row.all).is_hovered and then
       item_open (recent_row) and then not item_open (other_row),
       "Window-routed popup motion must establish Menu Item hover and " &
       "preserve " &
       "the root popup while opening the submenu.");

    -- Retiring the popup while its row is still hovered must retire the
    -- Window-owned hover authority before destroying the overlay subtree.
    Guiyom.Widget.Window.Presentation.hide_popup (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) =
         0 and then
       not Guiyom.Widget.Menu_Item_View.Object'class
         (recent_row.all).is_hovered,
       "Popup retirement must deliver Mouse_Leave and release hover " &
       "authority " &
       "from a row in the retiring overlay subtree.");

    release_hold (recent_popup);
    release_hold (other_row);
    release_hold (recent_row);
    release_hold (root_view);
    release_hold (root_popup);

    dispatch_window_click (header);
    Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
      (window, Guiyom.Widget.Widget_Access(bar), root_popup, popup_state);
    root_id := Guiyom.Widget.Window.Tester.popup_overlay_id_at_depth_for_test
      (window, 1);
    root_view := Guiyom.Widget.Tester.retain_child_for_test (root_popup.all, 1);
    recent_row := retain_direct_item (root_view, 1);
    other_row := retain_direct_item (root_view, 2);
    dispatch_enter (recent_row);
    Guiyom.Widget.Window.Presentation.retain_child_popup
      (window, root_popup, recent_popup);

    projects_row := retain_direct_item (recent_popup, 1);
    dispatch_enter (projects_row);
    Guiyom.Widget.Window.Presentation.retain_child_popup
      (window, recent_popup, projects_popup);
    projects_id := Guiyom.Widget.Window.Tester.popup_overlay_id_at_depth_for_test
      (window, 3);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 3 and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 3 and then
       item_open (recent_row) and then item_open (projects_row),
       "Nested submenu open must retain both visible ancestors and their open-row state.");

    recent_action_row := retain_direct_item (recent_popup, 2);
    dispatch_enter (recent_action_row);
    Clair.Test.Assertions.assert_true
      (reporter,
       recent_action_row.is_enabled and then
       recent_action_row.is_hit_test_enabled,
       "An activation-disabled Action row must remain enabled for pointer navigation and hit testing.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       state.execution_count,
       0,
       "Hovering an activation-disabled Action row must not execute its Action.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window),
       2,
       "Hovering an activation-disabled Action row must truncate the deeper popup suffix.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window),
       2,
       "Disabled-Action hover must leave only the root and current parent popup active.");
    Clair.Test.Assertions.assert_true
      (reporter,
       item_open (recent_row) and then not item_open (projects_row),
       "Disabled-Action hover must preserve its parent submenu while clearing the retired child row state.");

    release_hold (projects_popup);
    dispatch_enter (projects_row);
    Guiyom.Widget.Window.Presentation.retain_child_popup
      (window, recent_popup, projects_popup);
    projects_id := Guiyom.Widget.Window.Tester.popup_overlay_id_at_depth_for_test
      (window, 3);

    for iteration in 1 .. 1_000 loop
      dispatch_enter (projects_row);
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_overlay_id_at_depth_for_test (window, 3) =
         projects_id and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 3,
       "Equivalent submenu enter events must not reconstruct the already-active child popup.");

    dispatch_enter (other_row);
    Guiyom.Widget.Window.Presentation.retain_child_popup
      (window, root_popup, other_popup);
    Clair.Test.Assertions.assert_true
      (reporter,
       other_popup /= null and then
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 2 and then
       Guiyom.Widget.Window.Tester.popup_overlay_id_at_depth_for_test (window, 1) =
         root_id and then
       not item_open (recent_row) and then item_open (other_row),
       "Sibling submenu hover must preserve ancestors while retiring only the previous descendant suffix.");

    other_action_row := retain_direct_item (other_popup, 1);
    dispatch_press (other_action_row);
    dispatch_release (other_action_row);

    Clair.Test.Assertions.assert_true
      (reporter,
       state.execution_count = 1 and then
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 0 and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 0 and then
       not Guiyom.Widget.Menu_Item_View.Tester.is_open_for_test
         (Guiyom.Widget.Menu_Item_View.Object'class(header.all)),
       "Action activation must retire the complete popup chain before executing exactly once.");

    -- Reopen one child and cross the Menu_Bar owner scope through real Window
    -- routing. A sibling hover must replace the whole cascade, and the next
    -- sibling click must switch back in one gesture rather than being swallowed
    -- as an outside-popup dismissal.
    release_hold (other_action_row);
    release_hold (other_popup);
    release_hold (projects_popup);
    release_hold (recent_action_row);
    release_hold (projects_row);
    release_hold (recent_popup);
    release_hold (other_row);
    release_hold (recent_row);
    release_hold (root_view);
    release_hold (root_popup);

    -- Reopen the File root and drive the same cascade through the Window focus
    -- route. No keyboard-only menu stack/current state is introduced.
    dispatch_window_click (header);
    Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
      (window, Guiyom.Widget.Widget_Access(bar), root_popup, popup_state);
    root_id := Guiyom.Widget.Window.Tester.popup_overlay_id_at_depth_for_test
      (window, 1);
    root_view := Guiyom.Widget.Tester.retain_child_for_test (root_popup.all, 1);
    recent_row := retain_direct_item (root_view, 1);
    other_row := retain_direct_item (root_view, 2);
    window.request_widget_focus (recent_row);

    dispatch_window_key_press (Guiyom.Events.Standard_Tab);
    Clair.Test.Assertions.assert_true
      (reporter,
       other_row.is_focused and then not recent_row.is_focused,
       "Tab in an active root Menu popup must stay in the popup scope and advance to the next selectable row.");

    dispatch_window_key_press (Guiyom.Events.Standard_Tab);
    Clair.Test.Assertions.assert_true
      (reporter,
       recent_row.is_focused and then not other_row.is_focused,
       "Tab at the end of an active root Menu popup must wrap inside that popup instead of escaping to Window content.");

    dispatch_window_key_press
      (Guiyom.Events.Standard_Tab, shift => True);
    Clair.Test.Assertions.assert_true
      (reporter,
       other_row.is_focused and then not recent_row.is_focused,
       "Shift+Tab at the beginning of an active root Menu popup must wrap backward inside that popup.");

    window.request_widget_focus (recent_row);
    dispatch_window_key_press (Guiyom.Events.Standard_Right);
    Guiyom.Widget.Window.Presentation.retain_child_popup
      (window, root_popup, recent_popup);
    projects_row := retain_direct_item (recent_popup, 1);
    recent_action_row := retain_direct_item (recent_popup, 2);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 2 and then
       item_open (recent_row) and then
       projects_row.is_focused and then
       not recent_action_row.is_focused,
       "Right on a focused Submenu row must open its authoritative child and focus the first selectable child row.");

    dispatch_window_key_press (Guiyom.Events.Standard_Tab);
    Clair.Test.Assertions.assert_true
      (reporter,
       projects_row.is_focused and then not recent_action_row.is_focused,
       "Tab in a child popup with one selectable row must skip the disabled Action and remain inside the deepest popup.");

    dispatch_window_key_press (Guiyom.Events.Standard_Tab);
    Clair.Test.Assertions.assert_true
      (reporter,
       projects_row.is_focused and then not recent_action_row.is_focused,
       "Repeated Tab in a one-selectable-row child popup must wrap to the same row without escaping to its parent.");

    dispatch_window_key_press
      (Guiyom.Events.Standard_Tab, shift => True);
    Clair.Test.Assertions.assert_true
      (reporter,
       projects_row.is_focused and then not recent_action_row.is_focused,
       "Shift+Tab in a one-selectable-row child popup must remain contained and skip the disabled Action.");

    window.request_widget_focus (projects_row);
    dispatch_window_key_press (Guiyom.Events.Standard_Right);
    Guiyom.Widget.Window.Presentation.retain_child_popup
      (window, recent_popup, projects_popup);
    project_action_row := retain_direct_item (projects_popup, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 3 and then
       item_open (recent_row) and then item_open (projects_row) and then
       project_action_row.is_focused,
       "A second Right must descend one more popup level without replacing visible ancestors.");

    dispatch_window_key_press (Guiyom.Events.Standard_Left);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window),
       2,
       "Left in a nested child must retire only that popup level.");
    Clair.Test.Assertions.assert_true
      (reporter,
       item_open (recent_row) and then not item_open (projects_row),
       "Left in a nested child must preserve the parent open state while clearing the retired child anchor.");
    Clair.Test.Assertions.assert_true
      (reporter,
       projects_row.is_enabled and then projects_row.is_focusable,
       "The retained parent Submenu row must remain eligible for focus after its child level closes.");
    Clair.Test.Assertions.assert_true
      (reporter,
       projects_row.is_focused,
       "Left in a nested child must restore Window focus to its retained parent Submenu row.");
    Clair.Test.Assertions.assert_true
      (reporter,
       not project_action_row.is_focused,
       "Retiring a focused child popup must clear the retained old row focus presentation state.");
    release_hold (project_action_row);
    release_hold (projects_popup);

    dispatch_window_key_press (Guiyom.Events.Standard_Right);
    Guiyom.Widget.Window.Presentation.retain_child_popup
      (window, recent_popup, projects_popup);
    project_action_row := retain_direct_item (projects_popup, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 3 and then
       project_action_row.is_focused,
       "Right after a keyboard close must reopen the child and re-enter its first row.");

    dispatch_window_key_press (Guiyom.Events.Standard_Escape);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 2 and then
       projects_row.is_focused and then not item_open (projects_row),
       "Escape in a nested child must close only that current level and restore parent-row focus.");
    release_hold (project_action_row);
    release_hold (projects_popup);

    dispatch_window_key_press (Guiyom.Events.Standard_Escape);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 1 and then
       recent_row.is_focused and then
       not item_open (recent_row) and then not item_open (projects_row),
       "Escape from the first child level must preserve the root and restore focus to the root Submenu row.");
    release_hold (recent_action_row);
    release_hold (projects_row);
    release_hold (recent_popup);

    -- Pointer-open a child while keyboard focus remains on its parent row.
    -- Left must retire only the visible child suffix, not the focused root.
    dispatch_enter (recent_row);
    Guiyom.Widget.Window.Presentation.retain_child_popup
      (window, root_popup, recent_popup);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 2 and then
       recent_row.is_focused and then item_open (recent_row),
       "Pointer-opened child must coexist with the existing parent-row keyboard focus.");

    dispatch_window_key_press (Guiyom.Events.Standard_Left);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 1 and then
       recent_row.is_focused and then not item_open (recent_row),
       "Left with a pointer-open child must close only that child suffix and preserve the focused parent row.");
    release_hold (recent_popup);

    dispatch_window_key_press (Guiyom.Events.Standard_Right);
    Guiyom.Widget.Window.Presentation.retain_child_popup
      (window, root_popup, recent_popup);
    projects_row := retain_direct_item (recent_popup, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 2 and then
       projects_row.is_focused,
       "Right must remain usable after pointer/keyboard suffix convergence.");

    dispatch_window_key_press (Guiyom.Events.Standard_Escape);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 1 and then
       recent_row.is_focused,
       "Escape must return from the pointer/keyboard-opened child to its retained root row.");
    release_hold (projects_row);
    release_hold (recent_popup);

    dispatch_window_key_press (Guiyom.Events.Standard_Escape);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 0 and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 0 and then
       not item_open (header) and then
       header.is_focused and then
       not recent_row.is_focused,
       "Escape at the root level must retire the complete popup chain and restore focus to the live Menu_Bar header.");

    release_hold (other_row);
    release_hold (recent_row);
    release_hold (root_view);
    release_hold (root_popup);

    -- Continue the existing real-Window pointer integration coverage.
    dispatch_window_click (header);
    Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
      (window, Guiyom.Widget.Widget_Access(bar), root_popup, popup_state);
    root_view := Guiyom.Widget.Tester.retain_child_for_test (root_popup.all, 1);
    recent_row := retain_direct_item (root_view, 1);
    dispatch_enter (recent_row);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 2 and then
       item_open (header) and then not item_open (edit_header),
       "Menu_Bar root must remain active while its submenu cascade is open.");

    dispatch_window_motion (edit_header);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 1 and then
       not item_open (header) and then item_open (edit_header),
       "Sibling header hover must replace the complete old cascade while preserving Menu_Bar hot tracking.");

    dispatch_window_click (header);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 1 and then
       item_open (header) and then not item_open (edit_header),
       "Sibling header click with another root active must switch in one gesture even after a cascade.");

    Guiyom.Widget.Window.Presentation.hide_popup (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 0 and then
       not item_open (header) and then not item_open (edit_header),
       "Final root dismissal must clear both top-level active-header states.");

    release_hold (recent_row);
    release_hold (root_view);
    release_hold (root_popup);
    release_hold (edit_header);
    release_hold (header);

    destroy_bar (bar);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       state.destroy_count,
       3,
       "Destroying Menu_Bar after cascade use must release all retained Actions exactly once.");

    Guiyom.Widget.Window.destroy (window);
    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
  exception
    when others =>
      cleanup;
      raise;
  end test_menu_cascade_interaction;

  procedure run_action_callback_reentry_case
    (reporter : in out Clair.Test.Reporter.Context;
     path : Activation_Path;
     change_focus : Boolean)
  is
    state : aliased Menu_Reentry_State;
    session : aliased Guiyom.Session.Context;
    window : aliased Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    root : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    file_menu : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    reentry_model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action_transfer : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create
        (name       => "menu-reentry",
         callback   => on_menu_reentry_execute'access,
         user_data  => reentry_state_address (state'access),
         destroy_cb => on_menu_reentry_destroy'access);
    action_hold : Guiyom.Actions.Action_Access := null;
    bar : Guiyom.Widget.Menu_Bar.Menu_Bar_Access := null;
    row : Guiyom.Widget.Widget_Access := null;
    header : Guiyom.Widget.Widget_Access := null;
    prepared_popup : Guiyom.Widget.Menu_View.Menu_View_Access := null;
    session_initialized : Boolean := False;
    baseline_action_refs : Natural := 0;

    procedure dispatch_key_press
      (key : Guiyom.Events.Standard_Key)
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
      (key : Guiyom.Events.Standard_Key)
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

    procedure release_widget_hold
      (value : in out Guiyom.Widget.Widget_Access) is
    begin
      if value /= null then
        Guiyom.Widget.release_live (value);
        value := null;
      end if;
    end release_widget_hold;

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

      if state.popup /= null then
        destroy_view (state.popup);
      end if;
      destroy_view (prepared_popup);
      release_widget_hold (header);
      release_widget_hold (row);
      destroy_bar (bar);

      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;

      Guiyom.Menus.destroy (root);
      Guiyom.Menus.destroy (file_menu);
      Guiyom.Menus.destroy (reentry_model);
      state.action := null;
      Guiyom.Actions.release (action_transfer);
      Guiyom.Actions.release (action_hold);
      finalize_session;
    exception
      when others =>
        null;
    end cleanup;
  begin
    Guiyom.Actions.retain (action_transfer.all);
    action_hold := action_transfer;
    state.action := action_hold;
    append_owned_action (file_menu, "Reenter", action_transfer);
    append_owned_submenu (root, "File", file_menu);

    Guiyom.Menus.append_separator (reentry_model.all);
    prepared_popup := Guiyom.Widget.Menu_View.create (reentry_model);
    Guiyom.Menus.destroy (reentry_model);
    state.popup := prepared_popup;
    prepared_popup := null;

    bar := Guiyom.Widget.Menu_Bar.create (root);
    Guiyom.Menus.destroy (root);

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 640, height => 480),
       title               => "Menu Action callback reentry");
    state.window := window'unchecked_access;
    if change_focus then
      state.next_focus := Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Button.create ("Callback focus"));
      window.add_child (state.next_focus);
      state.next_focus.arrange
        ((x => 300, y => 300, width => 120, height => 40));
    end if;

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
    release_widget_hold (row);
    state.header := header;
    window.request_widget_focus (header);

    baseline_action_refs :=
      Guiyom.Actions.Tester.reference_count_for_test (action_hold.all);
    Clair.Test.Assertions.assert_true
      (reporter,
       baseline_action_refs = 2 and then header.is_focused,
       "Menu reentry fixture must begin with observer+Menu_Bar Action ownership.");

    if path in Pointer | Pointer_Then_Keyboard then
      click_header (window, header);
      if path = Pointer_Then_Keyboard then
        dispatch_key_press (Guiyom.Events.Standard_Down);
      end if;
    else
      dispatch_key_press (Guiyom.Events.Standard_Down);
    end if;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 1 and then
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 1 and then
       Guiyom.Actions.Tester.reference_count_for_test (action_hold.all) =
         baseline_action_refs + 1,
       "Opening the root must add exactly one projected Snapshot Action hold.");

    if pointer_activation (path) then
      click_first_action (window, bar);
    else
      dispatch_key_press (Guiyom.Events.Standard_Enter);
      dispatch_key_release (Guiyom.Events.Standard_Enter);
    end if;

    Clair.Test.Assertions.assert_true
      (reporter,
       state.callback_count = 1 and then
       state.old_chain_retired and then
       state.callback_focus_restored and then
       state.callback_focus_visible = not pointer_activation (path) and then
       state.callback_focus_cue = not pointer_activation (path) and then
       state.callback_overlay_count =
         (if pointer_activation (path) then 1 else 0)
       and then state.callback_action_refs = baseline_action_refs +
         (if pointer_activation (path) then 2 else 1),
       "Action callback must observe retired publication and restored header " &
       "focus/intent; pointer traversal still retains old storage and " &
       "Snapshot: " & path'image);

    Clair.Test.Assertions.assert_true
      (reporter,
       state.popup = null and then
       state.new_popup_id /=
         Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID and then
       Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (window) =
         state.new_popup_id and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 1 and then
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 1,
       "A popup published by Action callback reentry must remain the newer authoritative chain after old activation returns.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Actions.Tester.reference_count_for_test (action_hold.all) =
         baseline_action_refs and then
       (if change_focus then state.next_focus.is_focused and then
          state.next_focus.is_focus_visible and then
          has_focus_cue (state.next_focus)
        else header.is_focused and then
          header.is_focus_visible = not pointer_activation (path) and then
          has_focus_cue (header) = not pointer_activation (path)),
       "Old cleanup must preserve callback focus and intent: " & path'image &
       " change_focus=" & change_focus'image &
       " refs=" & Guiyom.Actions.Tester.reference_count_for_test
         (action_hold.all)'image &
       " header_focus=" & header.is_focused'image &
       " header_visible=" & header.is_focus_visible'image &
       " header_cue=" & has_focus_cue (header)'image &
       (if change_focus then
          " next_focus=" & state.next_focus.is_focused'image &
          " next_visible=" & state.next_focus.is_focus_visible'image &
          " next_cue=" & has_focus_cue (state.next_focus)'image
        else ""));

    if not change_focus then
      dispatch_native_focus (window, False);
      Clair.Test.Assertions.assert_true
        (reporter, not header.is_focus_visible and then
         not has_focus_cue (header),
         "Native deactivation must hide the returned header cue.");
      dispatch_native_focus (window, True);
      Clair.Test.Assertions.assert_true
        (reporter, header.is_focused and then
         header.is_focus_visible = not pointer_activation (path) and then
         has_focus_cue (header) = not pointer_activation (path),
         "Native reactivation must preserve pointer-hidden or " &
         "keyboard-visible return intent.");
    end if;

    Guiyom.Widget.Window.Presentation.hide_popup (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 0 and then
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 0,
       "Explicitly dismissing the callback-published popup must retire only that newer chain.");

    destroy_bar (bar);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Actions.Tester.reference_count_for_test (action_hold.all),
       1,
       "Menu_Bar teardown after reentry must release its Snapshot Action hold.");

    state.action := null;
    Guiyom.Actions.release (action_hold);
    Clair.Test.Assertions.assert_true
      (reporter,
       action_hold = null and then state.destroy_count = 1,
       "Reentry Action must be destroyed exactly once after the final observer release.");

    release_widget_hold (header);
    Guiyom.Widget.Window.destroy (window);
    state.window := null;
    finalize_session;
  exception
    when others =>
      cleanup;
      raise;
  end run_action_callback_reentry_case;

  procedure test_action_callback_reentry_preserves_newer_popup
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    for path in Activation_Path loop
      run_action_callback_reentry_case (reporter, path, change_focus => False);
      run_action_callback_reentry_case (reporter, path, change_focus => True);
    end loop;
  end test_action_callback_reentry_preserves_newer_popup;

  procedure test_action_callback_failure_boundaries
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure run_case
      (mode : Callback_Boundary_Mode;
       path : Activation_Path)
    is
      state : aliased Callback_Boundary_State := (mode => mode, others => <>);
      session : aliased Guiyom.Session.Context;
      window : aliased Guiyom.Widget.Window.Handle :=
        Guiyom.Widget.Window.NULL_HANDLE;
      root : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
      file_menu : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
      action_transfer : Guiyom.Actions.Action_Access :=
        Guiyom.Actions.create
          (name       => "menu-callback-boundary",
           callback   => on_callback_boundary_execute'access,
           user_data  => callback_boundary_address (state'access),
           destroy_cb => on_callback_boundary_destroy'access);
      action_hold : Guiyom.Actions.Action_Access := null;
      bar : Guiyom.Widget.Menu_Bar.Menu_Bar_Access := null;
      row : Guiyom.Widget.Widget_Access := null;
      header : Guiyom.Widget.Widget_Access := null;
      session_initialized : Boolean := False;
      baseline_action_refs : Natural := 0;
      callback_failure_seen : Boolean := False;

      procedure dispatch_key_press
        (key : Guiyom.Events.Standard_Key)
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
        (key : Guiyom.Events.Standard_Key)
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

      procedure release_widget_hold
        (value : in out Guiyom.Widget.Widget_Access) is
      begin
        if value /= null then
          Guiyom.Widget.release_live (value);
          value := null;
        end if;
      end release_widget_hold;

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

        release_widget_hold (header);
        release_widget_hold (row);

        if mode = Raise_Callback_Failure then
          destroy_bar (bar);
        else
          -- Window destruction owns the child teardown. The raw observation
          -- pointer is stale after callback-initiated Window destruction.
          bar := null;
        end if;

        if not window.is_null then
          Guiyom.Widget.Window.destroy (window);
        end if;

        Guiyom.Menus.destroy (root);
        Guiyom.Menus.destroy (file_menu);
        state.action := null;
        Guiyom.Actions.release (action_transfer);
        Guiyom.Actions.release (action_hold);
        finalize_session;
      exception
        when others =>
          null;
      end cleanup;
    begin
      Guiyom.Actions.retain (action_transfer.all);
      action_hold := action_transfer;
      state.action := action_hold;
      append_owned_action (file_menu, "Boundary", action_transfer);
      append_owned_submenu (root, "File", file_menu);

      bar := Guiyom.Widget.Menu_Bar.create (root);
      Guiyom.Menus.destroy (root);

      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      session_initialized := True;
      window := Guiyom.Widget.Window.create
        (context             => session'unchecked_access,
         initial_client_size => (width => 640, height => 480),
         title               => "Menu Action callback boundary");
      state.window := window'unchecked_access;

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
      release_widget_hold (row);
      state.header := header;
      window.request_widget_focus (header);

      baseline_action_refs :=
        Guiyom.Actions.Tester.reference_count_for_test (action_hold.all);
      Clair.Test.Assertions.assert_true
        (reporter,
         baseline_action_refs = 2 and then header.is_focused,
         "Callback-boundary fixture must begin with observer+Menu_Bar Action ownership.");

      if pointer_activation (path) then
        click_header (window, header);
      else
        dispatch_key_press (Guiyom.Events.Standard_Down);
      end if;
      begin
        if pointer_activation (path) then
          click_first_action (window, bar);
        else
          dispatch_key_press (Guiyom.Events.Standard_Enter);
          dispatch_key_release (Guiyom.Events.Standard_Enter);
        end if;
      exception
        when failure : Program_Error =>
          if mode /= Raise_Callback_Failure or else
             Ada.Exceptions.Exception_Message (failure) /=
               "injected Menu Action callback failure"
          then
            raise;
          end if;
          callback_failure_seen := True;
      end;

      Clair.Test.Assertions.assert_true
        (reporter,
         state.callback_count = 1 and then
         state.old_chain_retired and then
         state.callback_focus_restored and then
         state.callback_focus_visible = not pointer_activation (path) and then
         state.callback_focus_cue = not pointer_activation (path) and then
         state.callback_overlay_count =
         (if pointer_activation (path) then 1 else 0)
         and then state.callback_action_refs = baseline_action_refs +
           (if pointer_activation (path) then 2 else 1),
         "Failure/destruction callbacks must observe logical retirement and " &
         "restored focus, without premature traversal storage release: " &
         path'image);

      case mode is
        when Raise_Callback_Failure =>
          Clair.Test.Assertions.assert_true
            (reporter,
             callback_failure_seen and then
             not window.is_null and then
             Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 0 and then
             Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 0 and then
             header.is_focused and then
             header.is_focus_visible = not pointer_activation (path) and then
             has_focus_cue (header) = not pointer_activation (path) and then
             Guiyom.Actions.Tester.reference_count_for_test (action_hold.all) =
               baseline_action_refs,
             "Injected Action callback failure must propagate after old-chain retirement and release the executing hold without resurrecting popup authority.");

          destroy_bar (bar);
          Clair.Test.Assertions.assert_equal_natural
            (reporter,
             Guiyom.Actions.Tester.reference_count_for_test (action_hold.all),
             1,
             "Menu_Bar teardown after callback failure must release its Snapshot Action hold.");

        when Destroy_Window_In_Callback =>
          Clair.Test.Assertions.assert_true
            (reporter,
             state.window_destroyed and then window.is_null,
             "Window destruction inside Action callback must consume the Window handle before callback return.");
          Clair.Test.Assertions.assert_equal_natural
            (reporter,
             state.post_destroy_action_refs,
             (if pointer_activation (path) then 4 else 3),
             "Window destruction inside dispatch must retain observer, " &
             "Menu_Bar, executing Action and any pointer-traversal Snapshot " &
             "until unwind.");
          Clair.Test.Assertions.assert_equal_natural
            (reporter,
             Guiyom.Actions.Tester.reference_count_for_test (action_hold.all),
             1,
             "After callback return, Window/Menu ownership and the executing Action hold must both be released.");
          bar := null;
      end case;

      state.action := null;
      Guiyom.Actions.release (action_hold);
      Clair.Test.Assertions.assert_true
        (reporter,
         action_hold = null and then state.destroy_count = 1,
         "Callback-boundary Action must be destroyed exactly once after the final observer release.");

      release_widget_hold (header);
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      state.window := null;
      finalize_session;
    exception
      when others =>
        cleanup;
        raise;
    end run_case;
  begin
    run_case (Raise_Callback_Failure, Keyboard);
    run_case (Destroy_Window_In_Callback, Keyboard);
    run_case (Raise_Callback_Failure, Pointer);
    run_case (Destroy_Window_In_Callback, Pointer);
  end test_action_callback_failure_boundaries;

  procedure test_context_attachment_owns_lifetime
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state      : aliased Callback_State;
    model      : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action     : Guiyom.Actions.Action_Access := create_action (state'access);
    button     : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Context target");
    target     : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(button);
    attachment : aliased Guiyom.Widget.Context_Menu.Attachment;

    procedure cleanup is
    begin
      begin
        Guiyom.Widget.Context_Menu.detach (attachment);
      exception
        when others =>
          null;
      end;
      if target /= null then
        Guiyom.Widget.destroy (target);
      end if;
      Guiyom.Menus.destroy (model);
      Guiyom.Actions.release (action);
    exception
      when others =>
        null;
    end cleanup;
  begin
    append_owned_action (model, "Context", action);
    Guiyom.Widget.Context_Menu.attach (attachment, target, model);
    Guiyom.Menus.destroy (model);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Context_Menu.is_attached (attachment) and then
       state.destroy_count = 0,
       "Context attachment must retain its target-independent Menu snapshot.");

    declare
      press_event : aliased constant Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Mouse_Button_Press,
         button => (x => 1, y => 1, which => Guiyom.Events.Right, others => <>),
         others => <>);
      no_window_rejected : Boolean := False;
    begin
      begin
        target.dispatch_event
          (Guiyom.Events.Mouse_Button_Press, press_event'access);
      exception
        when Program_Error =>
          no_window_rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter,
         no_window_rejected and then state.destroy_count = 0,
         "Context listener must build popup content from its retained Snapshot after model teardown.");
    end;

    Guiyom.Widget.destroy (target);
    Clair.Test.Assertions.assert_true
      (reporter,
       target = null and then
       Guiyom.Widget.Context_Menu.is_attached (attachment),
       "Context attachment must keep target storage valid through logical destroy.");

    Guiyom.Widget.Context_Menu.detach (attachment);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Context_Menu.is_attached (attachment) and then
       state.destroy_count = 1,
       "Context detach must release target and retained Menu actions exactly once.");

    Guiyom.Widget.Context_Menu.detach (attachment);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.destroy_count = 1,
       "Repeated Context detach must be idempotent.");
  exception
    when others =>
      cleanup;
      raise;
  end test_context_attachment_owns_lifetime;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Detached standalone roots own independent snapshots",
       test_detached_flat_root_ownership'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Detached standalone rejection preserves source ownership",
       test_detached_flat_root_rejection'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu_View retains source model actions",
       test_menu_view_retains_model_actions'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu_View copies retained snapshot lifetime",
       test_menu_view_copies_snapshot_lifetime'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu_View preserves separator and submenu presentation",
       test_menu_view_preserves_separator_and_submenu'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu_View submenu publishes Window popup",
       test_submenu_publishes_window_popup'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu popup uses Window focus for direct-row keyboard navigation",
       test_menu_view_keyboard_focus_navigation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Popup focus return is bounded by live Window ownership",
       test_popup_focus_return_lifetime'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu_Bar retains submenu tree",
       test_menu_bar_retains_submenu_tree'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu_Bar active root interaction",
       test_menu_bar_active_root_interaction'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu cascade preserves ancestors and retires descendant suffixes",
       test_menu_cascade_interaction'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu Action callback reentry preserves newer popup",
       test_action_callback_reentry_preserves_newer_popup'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Menu Action callback failure boundaries are deterministic",
       test_action_callback_failure_boundaries'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Context menu attachment owns retained lifetime",
       test_context_attachment_owns_lifetime'access);
  end run;

end Tests.Menu_Presentation_Lifetime;

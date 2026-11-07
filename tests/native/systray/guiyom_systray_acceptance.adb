-- ============================================================================
-- guiyom_systray_acceptance.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Text_IO;
with Clair.Event_Loop;
with Clair.Status;
with Clair.System_Tray;
with Guiyom.Actions;
with Guiyom.Menus;
with Guiyom.Systray;
with System;
with System.Address_To_Access_Conversions;

procedure Guiyom_Systray_Acceptance is

  package TIO renames Ada.Text_IO;

  use type Clair.Status.Code;
  use type Guiyom.Actions.Action_Access;
  use type Guiyom.Menus.Menu_Model_Access;

  type Event_Loop_Access is access all Clair.Event_Loop.Context;
  type Tray_Access is access all Guiyom.Systray.Context;

  type Callback_State is record
    event_loop       : Event_Loop_Access := null;
    tray             : Tray_Access := null;
    update_seen      : Boolean := False;
    replacement_seen : Boolean := False;
    nested_seen      : Boolean := False;
    reattach_seen    : Boolean := False;
    completed        : Boolean := False;
    failed           : Boolean := False;
  end record;

  package State_Conversions is new System.Address_To_Access_Conversions
    (Callback_State);

  use type State_Conversions.Object_Pointer;

  function to_address (value : access Callback_State) return System.Address is
  begin
    return State_Conversions.to_address
      (State_Conversions.Object_Pointer (value));
  end to_address;

  procedure on_update (user_data : System.Address);
  procedure on_replace (user_data : System.Address);
  procedure on_nested (user_data : System.Address);
  procedure on_reattach (user_data : System.Address);
  procedure on_quit (user_data : System.Address);

  procedure fail (message : String) is
  begin
    raise Program_Error with message;
  end fail;

  procedure require_ok
    (status  : Clair.Status.Code;
     context : String) is
  begin
    if status /= Clair.Status.OK then
      fail (context & ":" & Clair.Status.Code'Image (status));
    end if;
  end require_ok;

  procedure stop_callback_failure
    (state     : State_Conversions.Object_Pointer;
     operation : String;
     status    : Clair.Status.Code) is
  begin
    if state = null then
      return;
    end if;

    state.failed := True;
    TIO.Put_Line
      (TIO.Standard_Error,
       "[FAIL] " & operation & ":" & Clair.Status.Code'Image (status));

    if state.event_loop /= null then
      declare
        ignored : constant Clair.Status.Code :=
          Clair.Event_Loop.quit (state.event_loop.all);
        pragma Unreferenced (ignored);
      begin
        null;
      end;
    end if;
  end stop_callback_failure;

  procedure append_owned_action
    (model      : in out Guiyom.Menus.Menu_Model;
     label      : String;
     name       : String;
     callback   : Guiyom.Actions.Action_Callback;
     user_data  : System.Address)
  is
    action : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create (name, callback, user_data);
  begin
    Guiyom.Menus.append_item (model, label, action);
    action := null;
  exception
    when others =>
      if action /= null then
        Guiyom.Actions.release (action);
      end if;
      raise;
  end append_owned_action;

  function create_initial_menu
    (state_address : System.Address) return Guiyom.Menus.Menu_Model_Access
  is
    model : Guiyom.Menus.Menu_Model_Access := null;
  begin
    model := Guiyom.Menus.create;
    append_owned_action
      (model.all,
       "1. Update presentation",
       "systray-acceptance-update",
       on_update'Unrestricted_Access,
       state_address);
    append_owned_action
      (model.all,
       "2. Replace menu",
       "systray-acceptance-replace",
       on_replace'Unrestricted_Access,
       state_address);
    Guiyom.Menus.append_separator (model.all);
    append_owned_action
      (model.all,
       "Quit acceptance",
       "systray-acceptance-quit",
       on_quit'Unrestricted_Access,
       state_address);
    return model;
  exception
    when others =>
      if model /= null then
        Guiyom.Menus.destroy (model);
      end if;
      raise;
  end create_initial_menu;

  function create_replacement_menu
    (state_address : System.Address) return Guiyom.Menus.Menu_Model_Access
  is
    model   : Guiyom.Menus.Menu_Model_Access := null;
    submenu : Guiyom.Menus.Menu_Model_Access := null;
  begin
    model := Guiyom.Menus.create;
    submenu := Guiyom.Menus.create;
    append_owned_action
      (submenu.all,
       "3. Run nested action",
       "systray-acceptance-nested",
       on_nested'Unrestricted_Access,
       state_address);
    Guiyom.Menus.append_submenu
      (model.all, "3. Open nested submenu", submenu);
    submenu := null;

    append_owned_action
      (model.all,
       "4. Hide and reattach",
       "systray-acceptance-reattach",
       on_reattach'Unrestricted_Access,
       state_address);
    Guiyom.Menus.append_separator (model.all);
    append_owned_action
      (model.all,
       "5. Quit acceptance",
       "systray-acceptance-quit",
       on_quit'Unrestricted_Access,
       state_address);
    return model;
  exception
    when others =>
      if submenu /= null then
        Guiyom.Menus.destroy (submenu);
      end if;
      if model /= null then
        Guiyom.Menus.destroy (model);
      end if;
      raise;
  end create_replacement_menu;

  procedure on_update (user_data : System.Address)
  is
    state  : constant State_Conversions.Object_Pointer :=
      State_Conversions.to_pointer (user_data);
    status : Clair.Status.Code;
  begin
    if state = null or else state.tray = null then
      return;
    end if;

    status := Guiyom.Systray.set_title
      (state.tray.all, "Guiyom native adapter update passed");
    if status = Clair.Status.OK then
      status := Guiyom.Systray.set_status
        (state.tray.all, Clair.System_Tray.Needs_Attention);
    end if;
    if status = Clair.Status.OK then
      status := Guiyom.Systray.set_icon_name
        (state.tray.all, "dialog-warning-symbolic");
    end if;
    if status = Clair.Status.OK then
      status := Guiyom.Systray.set_tooltip
        (state.tray.all, "Guiyom live systray update succeeded");
    end if;

    if status /= Clair.Status.OK then
      stop_callback_failure (state, "live presentation update", status);
      return;
    end if;

    state.update_seen := True;
    TIO.Put_Line ("  [PASS] Guiyom Action updated native tray presentation.");
    TIO.Put_Line ("  Next: open the tray menu and choose 2. Replace menu.");
  exception
    when error : others =>
      state.failed := True;
      TIO.Put_Line
        (TIO.Standard_Error,
         "[FAIL] update callback raised: " & Ada.Exceptions.Exception_Information (error));
      if state.event_loop /= null then
        declare
          ignored : constant Clair.Status.Code :=
            Clair.Event_Loop.quit (state.event_loop.all);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      end if;
  end on_update;

  procedure on_replace (user_data : System.Address)
  is
    state  : constant State_Conversions.Object_Pointer :=
      State_Conversions.to_pointer (user_data);
    model  : Guiyom.Menus.Menu_Model_Access := null;
    status : Clair.Status.Code := Clair.Status.OK;
  begin
    if state = null or else state.tray = null then
      return;
    end if;
    if not state.update_seen then
      TIO.Put_Line ("  Complete step 1 before replacing the menu.");
      return;
    end if;

    model := create_replacement_menu (State_Conversions.to_address (state));
    status := Guiyom.Systray.set_menu (state.tray.all, model);
    Guiyom.Menus.destroy (model);

    if status /= Clair.Status.OK then
      stop_callback_failure (state, "native menu replacement", status);
      return;
    end if;

    state.replacement_seen := True;
    TIO.Put_Line ("  [PASS] Reentrant Guiyom menu replacement reached the native host.");
    TIO.Put_Line ("  Next: open 3. Open nested submenu and choose its action.");
  exception
    when error : others =>
      if model /= null then
        begin
          Guiyom.Menus.destroy (model);
        exception
          when others => null;
        end;
      end if;
      state.failed := True;
      TIO.Put_Line
        (TIO.Standard_Error,
         "[FAIL] replacement callback raised: " &
         Ada.Exceptions.Exception_Information (error));
      if state.event_loop /= null then
        declare
          ignored : constant Clair.Status.Code :=
            Clair.Event_Loop.quit (state.event_loop.all);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      end if;
  end on_replace;

  procedure on_nested (user_data : System.Address)
  is
    state  : constant State_Conversions.Object_Pointer :=
      State_Conversions.to_pointer (user_data);
    status : Clair.Status.Code;
  begin
    if state = null or else state.tray = null then
      return;
    end if;

    status := Guiyom.Systray.set_title
      (state.tray.all, "Guiyom nested native action passed");
    if status /= Clair.Status.OK then
      stop_callback_failure (state, "nested action update", status);
      return;
    end if;

    state.nested_seen := True;
    TIO.Put_Line ("  [PASS] Nested native menu action reached its retained Guiyom Action.");
    TIO.Put_Line ("  Next: choose 4. Hide and reattach.");
  exception
    when error : others =>
      state.failed := True;
      TIO.Put_Line
        (TIO.Standard_Error,
         "[FAIL] nested callback raised: " & Ada.Exceptions.Exception_Information (error));
      if state.event_loop /= null then
        declare
          ignored : constant Clair.Status.Code :=
            Clair.Event_Loop.quit (state.event_loop.all);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      end if;
  end on_nested;

  procedure on_reattach (user_data : System.Address)
  is
    state  : constant State_Conversions.Object_Pointer :=
      State_Conversions.to_pointer (user_data);
    status : Clair.Status.Code;
  begin
    if state = null or else state.tray = null then
      return;
    end if;
    if not state.nested_seen then
      TIO.Put_Line ("  Complete step 3 before hide/reattach.");
      return;
    end if;

    status := Guiyom.Systray.set_visible (state.tray.all, False);
    if status = Clair.Status.OK then
      status := Guiyom.Systray.set_visible (state.tray.all, True);
    end if;
    if status = Clair.Status.OK then
      status := Guiyom.Systray.set_tooltip
        (state.tray.all, "Guiyom hide/reattach succeeded; choose Quit acceptance");
    end if;

    if status /= Clair.Status.OK then
      stop_callback_failure (state, "hide/reattach", status);
      return;
    end if;

    state.reattach_seen := True;
    TIO.Put_Line ("  [PASS] Native hide/reattach completed without replacing adapter state.");
    TIO.Put_Line ("  Next: choose 5. Quit acceptance.");
  exception
    when error : others =>
      state.failed := True;
      TIO.Put_Line
        (TIO.Standard_Error,
         "[FAIL] reattach callback raised: " & Ada.Exceptions.Exception_Information (error));
      if state.event_loop /= null then
        declare
          ignored : constant Clair.Status.Code :=
            Clair.Event_Loop.quit (state.event_loop.all);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      end if;
  end on_reattach;

  procedure on_quit (user_data : System.Address)
  is
    state  : constant State_Conversions.Object_Pointer :=
      State_Conversions.to_pointer (user_data);
    status : Clair.Status.Code;
  begin
    if state = null or else state.event_loop = null then
      return;
    end if;

    if not state.update_seen or else not state.replacement_seen or else
       not state.nested_seen or else not state.reattach_seen
    then
      TIO.Put_Line ("  Acceptance is not complete; run the numbered actions in order.");
      if not state.update_seen then
        TIO.Put_Line ("    missing: 1. Update presentation");
      end if;
      if not state.replacement_seen then
        TIO.Put_Line ("    missing: 2. Replace menu");
      end if;
      if not state.nested_seen then
        TIO.Put_Line ("    missing: 3. Nested action");
      end if;
      if not state.reattach_seen then
        TIO.Put_Line ("    missing: 4. Hide and reattach");
      end if;
      return;
    end if;

    state.completed := True;
    status := Clair.Event_Loop.quit (state.event_loop.all);
    if status /= Clair.Status.OK then
      state.completed := False;
      stop_callback_failure (state, "event loop quit", status);
      return;
    end if;
    TIO.Put_Line ("  [PASS] Quit action reached the Guiyom adapter callback.");
  exception
    when error : others =>
      state.failed := True;
      TIO.Put_Line
        (TIO.Standard_Error,
         "[FAIL] quit callback raised: " & Ada.Exceptions.Exception_Information (error));
  end on_quit;

  event_loop      : aliased Clair.Event_Loop.Context;
  tray            : aliased Guiyom.Systray.Context;
  state           : aliased Callback_State;
  source_menu     : Guiyom.Menus.Menu_Model_Access := null;
  event_loop_live : Boolean := False;
  tray_live       : Boolean := False;

  procedure cleanup is
  begin
    if source_menu /= null then
      begin
        Guiyom.Menus.destroy (source_menu);
      exception
        when others => null;
      end;
    end if;

    if tray_live then
      begin
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Systray.set_visible (tray, False);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      exception
        when others => null;
      end;
      begin
        declare
          ignored : constant Clair.Status.Code := Guiyom.Systray.finalize (tray);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      exception
        when others => null;
      end;
      tray_live := False;
    end if;

    if event_loop_live and then state.event_loop /= null then
      begin
        declare
          ignored : constant Clair.Status.Code :=
            Clair.Event_Loop.finalize (event_loop);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      exception
        when others => null;
      end;
      event_loop_live := False;
    end if;
  end cleanup;

begin
  TIO.Put_Line ("=== Guiyom native Systray adapter acceptance ===");
  TIO.Put_Line ("This fixture uses Clair's accepted SNI/DBusMenu native backend in menu-only mode.");
  TIO.Put_Line ("It validates the Guiyom Action/Menu adapter over the real native backend.");

  require_ok
    (Clair.Event_Loop.initialize (event_loop),
     "Event Loop initialization failed");
  event_loop_live := True;

  state.event_loop := event_loop'Unchecked_Access;
  state.tray       := tray'Unchecked_Access;

  require_ok
    (Guiyom.Systray.initialize (tray, event_loop'Unchecked_Access),
     "Guiyom systray adapter initialization failed");
  tray_live := True;

  require_ok
    (Guiyom.Systray.set_title (tray, "Guiyom systray adapter acceptance"),
     "initial title publication failed");
  require_ok
    (Guiyom.Systray.set_status (tray, Clair.System_Tray.Active),
     "initial status publication failed");
  require_ok
    (Guiyom.Systray.set_icon_name (tray, "dialog-information-symbolic"),
     "initial icon publication failed");
  require_ok
    (Guiyom.Systray.set_tooltip
       (tray, "Guiyom native adapter acceptance: open the tray menu"),
     "initial tooltip publication failed");

  source_menu := create_initial_menu (to_address (state'Unchecked_Access));
  require_ok
    (Guiyom.Systray.set_menu (tray, source_menu),
     "initial Guiyom menu publication failed");

  -- The adapter owns a retained semantic snapshot after set_menu. Destroy the
  -- caller-owned source tree before any native callback to prove that the real
  -- desktop path does not borrow Menu_Model or Action storage from the caller.
  Guiyom.Menus.destroy (source_menu);

  require_ok
    (Guiyom.Systray.set_visible (tray, True),
     "native tray visibility request failed");

  TIO.Put_Line ("Look for the information tray icon and open its menu.");
  TIO.Put_Line ("Run the numbered actions in order:");
  TIO.Put_Line ("  1. Update presentation");
  TIO.Put_Line ("  2. Replace menu");
  TIO.Put_Line ("  3. Open nested submenu -> Run nested action");
  TIO.Put_Line ("  4. Hide and reattach");
  TIO.Put_Line ("  5. Quit acceptance");
  TIO.Put_Line ("The final Quit is refused until every required callback has run.");

  require_ok
    (Clair.Event_Loop.run (event_loop),
     "native systray Event Loop failed");

  if state.failed then
    fail ("a native Guiyom systray callback reported failure");
  end if;
  if not state.completed then
    fail ("native systray Event Loop stopped before acceptance completed");
  end if;

  require_ok
    (Guiyom.Systray.set_visible (tray, False),
     "final hide failed");
  require_ok
    (Guiyom.Systray.finalize (tray),
     "Guiyom systray adapter finalization failed");
  tray_live := False;
  state.tray := null;

  require_ok
    (Clair.Event_Loop.finalize (event_loop),
     "Event Loop finalization failed");
  state.event_loop := null;

  TIO.Put_Line ("Result: [SUCCESS] Guiyom native Systray adapter acceptance passed.");
exception
  when error : others =>
    TIO.Put_Line
      (TIO.Standard_Error,
       "Result: [FAILURE] " & Ada.Exceptions.Exception_Information (error));
    cleanup;
    Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end Guiyom_Systray_Acceptance;

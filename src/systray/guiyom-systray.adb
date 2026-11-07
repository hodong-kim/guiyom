-- ============================================================================
-- guiyom-systray.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers;
with Ada.Containers.Vectors;
with Ada.Exceptions;
with System;
with System.Address_To_Access_Conversions;

package body Guiyom.Systray is

  use type Clair.Event_Loop.Context_Access;
  use type Clair.Status.Code;
  use type Clair.System_Tray.Action_Id;
  use type Guiyom.Actions.Action_Access;
  use type Guiyom.Menus.Item_Kind;
  use type Guiyom.Menus.Menu_Model_Access;
  use type System.Address;

  package Context_Conversions is new
    System.Address_To_Access_Conversions (Context);
  use type Context_Conversions.Object_Pointer;

  function callback_owner (context : System.Address) return Context_Access is
    pointer : constant Context_Conversions.Object_Pointer :=
      Context_Conversions.To_Pointer (context);
  begin
    if context = System.Null_Address or else pointer = null then
      return null;
    end if;
    return Context_Access(pointer);
  end callback_owner;

  function activate_callback
    (context : System.Address) return Clair.Status.Code
  with Convention => C;

  function action_callback
    (action  : Clair.System_Tray.Action_Id;
     context : System.Address) return Clair.Status.Code
  with Convention => C;

  package Natural_Vectors is new Ada.Containers.Vectors
    (Index_Type   => Natural,
     Element_Type => Natural);

  package Continuation_Vectors is new Ada.Containers.Vectors
    (Index_Type   => Positive,
     Element_Type => Natural);

  function validate_owner (self : in out Context) return Clair.Status.Code
  is
    depth  : Natural;
    status : Clair.Status.Code;
  begin
    if self.state /= Active or else self.event_loop = null then
      return Clair.Status.INVALID_STATE;
    end if;

    status := Clair.Event_Loop.get_depth (self.event_loop.all, depth);
    pragma Unreferenced (depth);
    return status;
  end validate_owner;

  procedure finalize_builder
    (model       : in out Clair.System_Tray.Menu_Model;
     initialized : in out Boolean)
  is
    status : Clair.Status.Code;
  begin
    if not initialized then
      return;
    end if;

    status := Clair.System_Tray.finalize (model);
    initialized := False;
    if status /= Clair.Status.OK then
      raise Program_Error with
        "Guiyom.Systray: Clair menu builder finalization failed";
    end if;
  end finalize_builder;

  function build_clair_menu
    (snapshot : Guiyom.Menus.Snapshots.Snapshot;
     model    : in out Clair.System_Tray.Menu_Model)
  return Clair.Status.Code
  is
    count        : constant Natural := Guiyom.Menus.Snapshots.length (snapshot);
    first_child  : Natural_Vectors.Vector;
    last_child   : Natural_Vectors.Vector;
    next_sibling : Natural_Vectors.Vector;
    continuations : Continuation_Vectors.Vector;
    current      : Natural := 0;
    status       : Clair.Status.Code := Clair.Status.OK;
  begin
    if count = Natural'last then
      return Clair.Status.RANGE_ERROR;
    end if;

    for i in 0 .. count loop
      pragma Unreferenced (i);
      first_child.append (0);
      last_child.append (0);
      next_sibling.append (0);
    end loop;

    for index in 1 .. count loop
      declare
        parent : constant Natural :=
          Guiyom.Menus.Snapshots.parent_position_at (snapshot, index);
      begin
        if parent > count or else parent >= index or else
           (parent /= 0 and then
            Guiyom.Menus.Snapshots.kind_at (snapshot, Positive(parent)) /=
              Guiyom.Menus.Submenu)
        then
          return Clair.Status.CONTRACT_VIOLATION;
        end if;

        if first_child(parent) = 0 then
          first_child(parent) := index;
        else
          next_sibling(last_child(parent)) := index;
        end if;
        last_child(parent) := index;
      end;
    end loop;

    current := first_child(0);
    while current /= 0 or else not continuations.is_empty loop
      if current = 0 then
        status := Clair.System_Tray.end_submenu (model);
        if status /= Clair.Status.OK then
          return status;
        end if;
        current := continuations.last_element;
        continuations.delete_last;
      else
        case Guiyom.Menus.Snapshots.kind_at (snapshot, Positive(current)) is
          when Guiyom.Menus.Action_Item =>
            declare
              action_id : Clair.System_Tray.Action_Id;
            begin
              begin
                action_id := Clair.System_Tray.Action_Id(current);
              exception
                when Constraint_Error =>
                  return Clair.Status.RANGE_ERROR;
              end;

              if action_id = Clair.System_Tray.NO_ACTION then
                return Clair.Status.CONTRACT_VIOLATION;
              end if;

              status := Clair.System_Tray.append_action
                (model,
                 action_id,
                 Guiyom.Menus.Snapshots.label_at
                   (snapshot, Positive(current)),
                 enabled => Guiyom.Menus.Snapshots.enabled_at
                   (snapshot, Positive(current)));
            end;
            if status /= Clair.Status.OK then
              return status;
            end if;
            current := next_sibling(current);

          when Guiyom.Menus.Separator =>
            status := Clair.System_Tray.append_separator (model);
            if status /= Clair.Status.OK then
              return status;
            end if;
            current := next_sibling(current);

          when Guiyom.Menus.Submenu =>
            status := Clair.System_Tray.begin_submenu
              (model,
               Guiyom.Menus.Snapshots.label_at
                 (snapshot, Positive(current)));
            if status /= Clair.Status.OK then
              return status;
            end if;

            if first_child(current) = 0 then
              status := Clair.System_Tray.end_submenu (model);
              if status /= Clair.Status.OK then
                return status;
              end if;
              current := next_sibling(current);
            else
              continuations.append (next_sibling(current));
              current := first_child(current);
            end if;
        end case;
      end if;
    end loop;

    return Clair.Status.OK;
  exception
    when Storage_Error =>
      return Clair.Status.OUT_OF_MEMORY;
  end build_clair_menu;

  function initialize
    (self              : in out Context;
     event_loop        : Clair.Event_Loop.Context_Access;
     activation_action : Guiyom.Actions.Action_Access := null)
  return Clair.Status.Code
  is
    depth           : Natural;
    status          : Clair.Status.Code;
    activation_hold : Guiyom.Actions.Action_Access := null;
  begin
    if self.state /= Uninitialized then
      return Clair.Status.INVALID_STATE;
    end if;
    if event_loop = null then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    status := Clair.Event_Loop.get_depth (event_loop.all, depth);
    pragma Unreferenced (depth);
    if status /= Clair.Status.OK then
      return status;
    end if;

    if activation_action /= null then
      activation_hold := activation_action;
      Guiyom.Actions.retain (activation_hold.all);
    end if;

    status := Clair.System_Tray.initialize
      (self.native,
       event_loop,
       activate_callback'access,
       action_callback'access,
       self'address,
       activation_enabled => activation_hold /= null);
    if status /= Clair.Status.OK then
      if activation_hold /= null then
        Guiyom.Actions.release (activation_hold);
      end if;
      return status;
    end if;

    self.event_loop        := event_loop;
    self.activation_action := activation_hold;
    activation_hold       := null;
    self.state             := Active;
    return Clair.Status.OK;
  exception
    when others =>
      if activation_hold /= null then
        Guiyom.Actions.release (activation_hold);
      end if;
      raise;
  end initialize;

  function finalize (self : in out Context) return Clair.Status.Code
  is
    status          : Clair.Status.Code;
    activation_hold : Guiyom.Actions.Action_Access := null;
    first_failure   : Ada.Exceptions.Exception_Occurrence;
    failure_seen    : Boolean := False;

    procedure remember_failure
      (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failure_seen then
        Ada.Exceptions.save_occurrence (first_failure, error);
        failure_seen := True;
      end if;
    end remember_failure;
  begin
    status := validate_owner (self);
    if status /= Clair.Status.OK then
      return status;
    end if;

    status := Clair.System_Tray.finalize (self.native);
    if status /= Clair.Status.OK then
      return status;
    end if;

    -- Clair has closed callback admission. Publish adapter closure before any
    -- Action release can invoke external destruction callbacks reentrantly.
    self.state      := Uninitialized;
    self.event_loop := null;
    activation_hold := self.activation_action;
    self.activation_action := null;

    begin
      Guiyom.Menus.Snapshots.clear (self.current_menu);
    exception
      when error : others =>
        remember_failure (error);
    end;

    begin
      if activation_hold /= null then
        Guiyom.Actions.release (activation_hold);
      end if;
    exception
      when error : others =>
        remember_failure (error);
    end;

    if failure_seen then
      Ada.Exceptions.reraise_occurrence (first_failure);
    end if;
    return Clair.Status.OK;
  end finalize;

  function set_visible
    (self    : in out Context;
     visible : Boolean) return Clair.Status.Code
  is
    status : constant Clair.Status.Code := validate_owner (self);
  begin
    if status /= Clair.Status.OK then
      return status;
    end if;
    return Clair.System_Tray.set_visible (self.native, visible);
  end set_visible;

  function set_status
    (self       : in out Context;
     new_status : Clair.System_Tray.Tray_Status) return Clair.Status.Code
  is
    status : constant Clair.Status.Code := validate_owner (self);
  begin
    if status /= Clair.Status.OK then
      return status;
    end if;
    return Clair.System_Tray.set_status (self.native, new_status);
  end set_status;

  function set_icon_name
    (self      : in out Context;
     icon_name : String) return Clair.Status.Code
  is
    status : constant Clair.Status.Code := validate_owner (self);
  begin
    if status /= Clair.Status.OK then
      return status;
    end if;
    return Clair.System_Tray.set_icon_name (self.native, icon_name);
  end set_icon_name;

  function set_icon_rgba
    (self   : in out Context;
     pixels : Clair.System_Tray.Icon_RGBA_Bytes;
     width  : Positive;
     height : Positive) return Clair.Status.Code
  is
    status : constant Clair.Status.Code := validate_owner (self);
  begin
    if status /= Clair.Status.OK then
      return status;
    end if;
    return Clair.System_Tray.set_icon_rgba (self.native, pixels, width, height);
  end set_icon_rgba;

  function clear_icon_rgba
    (self : in out Context) return Clair.Status.Code
  is
    status : constant Clair.Status.Code := validate_owner (self);
  begin
    if status /= Clair.Status.OK then
      return status;
    end if;
    return Clair.System_Tray.clear_icon_rgba (self.native);
  end clear_icon_rgba;

  function set_title
    (self  : in out Context;
     title : String) return Clair.Status.Code
  is
    status : constant Clair.Status.Code := validate_owner (self);
  begin
    if status /= Clair.Status.OK then
      return status;
    end if;
    return Clair.System_Tray.set_title (self.native, title);
  end set_title;

  function set_tooltip
    (self    : in out Context;
     tooltip : String) return Clair.Status.Code
  is
    status : constant Clair.Status.Code := validate_owner (self);
  begin
    if status /= Clair.Status.OK then
      return status;
    end if;
    return Clair.System_Tray.set_tooltip (self.native, tooltip);
  end set_tooltip;

  function set_menu
    (self  : in out Context;
     model : Guiyom.Menus.Menu_Model_Access) return Clair.Status.Code
  is
    status              : Clair.Status.Code;
    candidate           : Guiyom.Menus.Snapshots.Snapshot;
    clair_model         : Clair.System_Tray.Menu_Model;
    builder_initialized : Boolean := False;
  begin
    status := validate_owner (self);
    if status /= Clair.Status.OK then
      return status;
    end if;

    if model /= null then
      Guiyom.Menus.Snapshots.capture (candidate, model);
    end if;

    status := Clair.System_Tray.initialize (clair_model);
    if status /= Clair.Status.OK then
      Guiyom.Menus.Snapshots.clear (candidate);
      return status;
    end if;
    builder_initialized := True;

    status := build_clair_menu (candidate, clair_model);
    if status = Clair.Status.OK then
      status := Clair.System_Tray.set_menu (self.native, clair_model);
      if status = Clair.Status.OK then
        Guiyom.Menus.Snapshots.exchange (self.current_menu, candidate);
      end if;
    end if;

    finalize_builder (clair_model, builder_initialized);
    Guiyom.Menus.Snapshots.clear (candidate);
    return status;
  exception
    when others =>
      begin
        finalize_builder (clair_model, builder_initialized);
      exception
        when others =>
          null;
      end;
      begin
        Guiyom.Menus.Snapshots.clear (candidate);
      exception
        when others =>
          null;
      end;
      raise;
  end set_menu;

  function dispatch_activation
    (self : in out Context) return Clair.Status.Code
  is
    action : Guiyom.Actions.Action_Access := null;
  begin
    if self.state /= Active or else self.activation_action = null then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    action := self.activation_action;
    Guiyom.Actions.retain (action.all);
    begin
      Guiyom.Actions.execute (action.all);
      Guiyom.Actions.release (action);
    exception
      when others =>
        if action /= null then
          begin
            Guiyom.Actions.release (action);
          exception
            when others =>
              null;
          end;
        end if;
        return Clair.Status.CALLBACK_FAILED;
    end;
    return Clair.Status.OK;
  end dispatch_activation;

  function dispatch_action
    (self   : in out Context;
     action : Clair.System_Tray.Action_Id) return Clair.Status.Code
  is
    position : Positive;
    held     : Guiyom.Actions.Action_Access := null;
  begin
    if self.state /= Active or else action = Clair.System_Tray.NO_ACTION then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    begin
      position := Positive(action);
    exception
      when Constraint_Error =>
        return Clair.Status.CONTRACT_VIOLATION;
    end;

    begin
      Guiyom.Menus.Snapshots.retain_action_at
        (self.current_menu, position, held);
    exception
      when Constraint_Error =>
        return Clair.Status.CONTRACT_VIOLATION;
    end;
    if held = null then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    begin
      Guiyom.Actions.execute (held.all);
      Guiyom.Actions.release (held);
    exception
      when others =>
        if held /= null then
          begin
            Guiyom.Actions.release (held);
          exception
            when others =>
              null;
          end;
        end if;
        return Clair.Status.CALLBACK_FAILED;
    end;
    return Clair.Status.OK;
  end dispatch_action;

  function activate_callback
    (context : System.Address) return Clair.Status.Code
  is
    owner : constant Context_Access := callback_owner (context);
  begin
    if owner = null then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;
    return dispatch_activation (owner.all);
  exception
    when others =>
      return Clair.Status.CALLBACK_FAILED;
  end activate_callback;

  function action_callback
    (action  : Clair.System_Tray.Action_Id;
     context : System.Address) return Clair.Status.Code
  is
    owner : constant Context_Access := callback_owner (context);
  begin
    if owner = null then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;
    return dispatch_action (owner.all, action);
  exception
    when others =>
      return Clair.Status.CALLBACK_FAILED;
  end action_callback;

end Guiyom.Systray;

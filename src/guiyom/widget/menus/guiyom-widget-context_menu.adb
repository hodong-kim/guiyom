-- ============================================================================
-- guiyom-widget-context_menu.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with System;
with System.Address_To_Access_Conversions;

with Guiyom.Events;
with Guiyom.Widget.Menu_View;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Presentation;

package body Guiyom.Widget.Context_Menu is

  use type Guiyom.Events.Mouse_Button_Kind;
  use type Guiyom.Widget.Menu_View.Menu_View_Access;

  package Attachment_Conversions is new System.Address_To_Access_Conversions
    (Attachment);
  use type Attachment_Conversions.Object_Pointer;

  function to_attachment (value : System.Address)
  return Attachment_Conversions.Object_Pointer is
  begin
    return Attachment_Conversions.to_pointer (value);
  end to_attachment;

  function on_right_click
    (sender    : access Guiyom.Widget.Object'class;
     event     : access constant Guiyom.Events.Event;
     user_data : System.Address)
  return Boolean
  is
    attachment : constant Attachment_Conversions.Object_Pointer :=
      to_attachment (user_data);
    menu       : Guiyom.Widget.Menu_View.Menu_View_Access := null;
    window     : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.find_owning_window
        (Guiyom.Widget.Widget_Access(sender));
    absolute_x : Guiyom.Coord;
    absolute_y : Guiyom.Coord;
  begin
    if event.button.which /= Guiyom.Events.Right or else attachment = null then
      return False;
    end if;

    if attachment.target = null then
      return False;
    end if;

    menu := Guiyom.Widget.Menu_View.create (attachment.snapshot, 0);
    begin
      -- Measure before registration so popup geometry is available.
      menu.measure
        ((horizontal =>
            (minimum => 0,
             maximum => Guiyom.finite_limit (4000)),
          vertical =>
            (minimum => 0,
             maximum => Guiyom.finite_limit (4000))));

      -- Event coordinates are sender-local; popup coordinates are absolute.
      sender.get_absolute_position (absolute_x, absolute_y);
      absolute_x := absolute_x + event.button.x;
      absolute_y := absolute_y + event.button.y;

      if window.is_null then
        raise Program_Error with
          "Context_Menu popup requires an owning Window";
      end if;

      Guiyom.Widget.Window.Presentation.show_popup
        (window,
         popup         => Guiyom.Widget.Widget_Access(menu),
         x             => absolute_x,
         y             => absolute_y,
         owner         => Guiyom.Widget.Widget_Access(sender),
         trap_tab      => True,
         restore_focus => True);

      -- Successful return is after Window's ownership linearization.
      menu := null;
    exception
      when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
        -- Window owns the menu even though post-publication work failed.
        menu := null;
        raise;

      when others =>
        if menu /= null then
          declare
            owned : Guiyom.Widget.Widget_Access :=
              Guiyom.Widget.Widget_Access(menu);
          begin
            Guiyom.Widget.destroy (owned);
            menu := null;
          end;
        end if;
        raise;
    end;

    return True;
  end on_right_click;

  procedure attach
    (self   : aliased in out Attachment;
     target : not null Guiyom.Widget.Widget_Access;
     model  : not null Guiyom.Menus.Menu_Model_Access)
  is
    retained : Boolean := False;
  begin
    if self.target /= null then
      raise Program_Error with
        "Guiyom.Widget.Context_Menu: attachment is already active";
    elsif not Guiyom.Menus.Snapshots.is_empty (self.snapshot) then
      raise Program_Error with
        "Guiyom.Widget.Context_Menu: inactive attachment owns a snapshot";
    end if;

    Guiyom.Menus.Snapshots.capture (self.snapshot, model);
    retained := Guiyom.Widget.retain_live (target);
    if not retained then
      Guiyom.Menus.Snapshots.clear (self.snapshot);
      raise Program_Error with
        "Guiyom.Widget.Context_Menu: target must be alive";
    end if;

    self.target := target;
    begin
      self.listener_id := target.add_listener
        (event     => Guiyom.Events.Mouse_Button_Press,
         handler   => on_right_click'access,
         user_data => self'address);
    exception
      when others =>
        self.target := null;
        Guiyom.Widget.release_live (target);
        begin
          Guiyom.Menus.Snapshots.clear (self.snapshot);
        exception
          when others =>
            null;
        end;
        raise;
    end;
  end attach;

  procedure detach (self : in out Attachment)
  is
    target        : constant Guiyom.Widget.Widget_Access := self.target;
    listener_id   : constant Guiyom.Widget.Listener_Id := self.listener_id;
    first_failure : Ada.Exceptions.Exception_Occurrence;
    failure_seen  : Boolean := False;

    procedure remember_failure
      (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failure_seen then
        Ada.Exceptions.save_occurrence (first_failure, error);
        failure_seen := True;
      end if;
    end remember_failure;
  begin
    if target = null then
      if not Guiyom.Menus.Snapshots.is_empty (self.snapshot) then
        Guiyom.Menus.Snapshots.clear (self.snapshot);
      end if;
      self.listener_id := Guiyom.Widget.NULL_LISTENER_ID;
      return;
    end if;

    -- remove_listener is the detachment linearization point. The caller
    -- serializes detach with target event dispatch, so no callback can still be
    -- using this Attachment once removal returns.
    target.remove_listener (Guiyom.Events.Mouse_Button_Press, listener_id);
    self.target      := null;
    self.listener_id := Guiyom.Widget.NULL_LISTENER_ID;

    begin
      Guiyom.Widget.release_live (target);
    exception
      when error : others =>
        remember_failure (error);
    end;

    begin
      Guiyom.Menus.Snapshots.clear (self.snapshot);
    exception
      when error : others =>
        remember_failure (error);
    end;

    if failure_seen then
      Ada.Exceptions.reraise_occurrence (first_failure);
    end if;
  end detach;

  function is_attached (self : Attachment) return Boolean is
  begin
    return self.target /= null;
  end is_attached;

end Guiyom.Widget.Context_Menu;

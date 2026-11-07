-- ============================================================================
-- guiyom-widget-menu_bar.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Guiyom.Widget.Menu_Item_View;
with Guiyom.Widget.Menu_Bar.Planning;
with Guiyom.Widget.Focus;
with Guiyom.Widget.Menu_View;
with Guiyom.Widget.Window.Presentation;
with Guiyom.Events;
with Guiyom.Protocol.Widget_Lifecycle;
with System;
with System.Storage_Elements;

package body Guiyom.Widget.Menu_Bar is

  use type Guiyom.Menus.Item_Kind;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Widget.Menu_View.Menu_View_Access;
  use type Guiyom.Widget.Layout.Row.Row_Access;
  use type Guiyom.Widget.Focus.Direction;
  use type Guiyom.Widget.Window.Handle;
  use type System.Storage_Elements.Integer_Address;

  type Root_Popup is new Guiyom.Widget.Object with record
    owner    : Menu_Bar_Access := null;
    header   : Guiyom.Widget.Widget_Access := null;
    position : Natural := 0;
    window   : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    view     : Guiyom.Widget.Menu_View.Menu_View_Access := null;
  end record;

  type Root_Popup_Access is access all Root_Popup'class;

  type Header_Operation is (Toggle_Root, Open_Root, Hot_Track_Root);

  overriding function on_measure
    (self        : in out Root_Popup;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result;

  overriding procedure on_arrange
    (self           : in out Root_Popup;
     allocated_rect : Guiyom.Rect);

  overriding procedure on_draw
    (self  : in out Root_Popup;
     batch : in out Guiyom.Render_Commands.Batch);

  overriding procedure on_destroying (self : in out Root_Popup);
  overriding procedure on_finalize_owned_resources (self : in out Root_Popup);

  function to_position (value : System.Address) return Positive
  is
    raw : constant System.Storage_Elements.Integer_Address :=
      System.Storage_Elements.to_integer (value);
  begin
    if raw = 0 or else
       raw > System.Storage_Elements.Integer_Address(Positive'last)
    then
      raise Program_Error with
        "Guiyom.Widget.Menu_Bar: invalid submenu position";
    end if;
    return Positive(raw);
  end to_position;

  function to_address (position : Positive) return System.Address is
  begin
    return System.Storage_Elements.to_address
      (System.Storage_Elements.Integer_Address(position));
  end to_address;

  procedure retain_owner
    (sender : access Guiyom.Widget.Object'class;
     owner  : out Guiyom.Widget.Widget_Access)
  is
    parent     : Guiyom.Widget.Widget_Access := null;
    owner_hold : Guiyom.Widget.Widget_Access := null;
  begin
    parent := sender.get_parent_retained;
    if parent = null then
      raise Program_Error with
        "Guiyom.Widget.Menu_Bar: menu header has no container";
    end if;

    begin
      owner_hold := parent.get_parent_retained;
    exception
      when others =>
        Guiyom.Widget.release_live (parent);
        raise;
    end;
    Guiyom.Widget.release_live (parent);

    if owner_hold = null or else owner_hold.all not in Object'class then
      if owner_hold /= null then
        Guiyom.Widget.release_live (owner_hold);
      end if;
      raise Program_Error with
        "Guiyom.Widget.Menu_Bar: invalid menu header owner";
    end if;

    owner := owner_hold;
  end retain_owner;

  procedure set_header_open
    (header : Guiyom.Widget.Widget_Access;
     state  : Boolean) is
  begin
    if header = null or else
       header.all not in Guiyom.Widget.Menu_Item_View.Object'class
    then
      raise Program_Error with
        "Guiyom.Widget.Menu_Bar: root popup header identity is invalid";
    end if;

    Guiyom.Widget.Menu_Item_View.set_open_state
      (Guiyom.Widget.Menu_Item_View.Object'class(header.all), state);
  end set_header_open;

  procedure clear_header_open_if_alive
    (header : Guiyom.Widget.Widget_Access)
  is
    probe : constant Guiyom.Widget.Widget_Access := header;
    retained : Boolean := False;
  begin
    if probe = null then
      return;
    end if;

    retained := Guiyom.Widget.retain_live (probe);
    if not retained then
      return;
    end if;

    begin
      set_header_open (probe, False);
    exception
      when others =>
        Guiyom.Widget.release_live (probe);
        raise;
    end;
    Guiyom.Widget.release_live (probe);
  end clear_header_open_if_alive;

  function record_popup_window
    (self   : in out Object'class;
     window : Guiyom.Widget.Window.Handle) return Boolean
  is
    accepted : Boolean := False;
    token    : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      if Guiyom.Widget.Object(self).lifecycle_state =
           Guiyom.Protocol.Widget_Lifecycle.Alive
      then
        self.popup_window := window;
        accepted := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return accepted;
  end record_popup_window;

  procedure clear_popup_window_if_retired
    (owner  : Menu_Bar_Access;
     window : Guiyom.Widget.Window.Handle)
  is
    owner_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(owner);
    state : Guiyom.Widget.Window.Presentation.Popup_Publication_State :=
      (revision =>
         Guiyom.Widget.Window.Presentation.INITIAL_POPUP_PUBLICATION_REVISION,
       is_current_owner => False);
    available : Boolean := False;
    retained  : Boolean := False;
    observed_window : Guiyom.Widget.Window.Handle := window;
    token     : Guiyom.Widget.Lock_Token;
  begin
    if owner = null or else window.is_null then
      return;
    end if;

    retained := Guiyom.Widget.retain_live (owner_ref);
    if not retained then
      return;
    end if;

    Guiyom.Widget.Window.Presentation.try_get_popup_publication_state
      (observed_window, owner_ref, state, available);

    if not available or else not state.is_current_owner then
      owner.acquire (token);
      begin
        if Guiyom.Widget.Object(owner.all).lifecycle_state =
             Guiyom.Protocol.Widget_Lifecycle.Alive and then
           owner.popup_window = window
        then
          owner.popup_window := Guiyom.Widget.Window.NULL_HANDLE;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);
    end if;

    retained := False;
    Guiyom.Widget.release_live (owner_ref);
  exception
    when others =>
      if retained then
        Guiyom.Widget.release_live (owner_ref);
      end if;
      raise;
  end clear_popup_window_if_retired;

  overriding function on_measure
    (self        : in out Root_Popup;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result is
  begin
    if self.view = null then
      raise Program_Error with
        "Guiyom.Widget.Menu_Bar: root popup has no Menu_View";
    end if;

    self.view.measure (constraints);
    return self.view.get_measure_result;
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Root_Popup;
     allocated_rect : Guiyom.Rect) is
  begin
    if self.view = null then
      raise Program_Error with
        "Guiyom.Widget.Menu_Bar: root popup has no Menu_View";
    end if;

    self.view.arrange
      ((x      => 0,
        y      => 0,
        width  => allocated_rect.width,
        height => allocated_rect.height));
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Root_Popup;
     batch : in out Guiyom.Render_Commands.Batch) is
  begin
    if self.is_visible then
      self.draw_visible_children (batch);
    end if;
  end on_draw;

  overriding procedure on_destroying (self : in out Root_Popup)
  is
    owner_snapshot  : constant Menu_Bar_Access := self.owner;
    header_snapshot : constant Guiyom.Widget.Widget_Access := self.header;
    window_snapshot : constant Guiyom.Widget.Window.Handle := self.window;
  begin
    clear_header_open_if_alive (header_snapshot);
    clear_popup_window_if_retired (owner_snapshot, window_snapshot);

    self.owner    := null;
    self.position := 0;
    self.window   := Guiyom.Widget.Window.NULL_HANDLE;
    self.view     := null;
  end on_destroying;

  overriding procedure on_finalize_owned_resources (self : in out Root_Popup)
  is
    header : Guiyom.Widget.Widget_Access := null;
    token  : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      header := self.header;
      self.header := null;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if header /= null then
      -- release_live can consume the active-reference authority before a later
      -- reclamation failure. Detach first so finalization retry never releases
      -- the same hold twice.
      Guiyom.Widget.release_live (header);
    end if;
  end on_finalize_owned_resources;

  function create_root_popup
    (owner    : not null Menu_Bar_Access;
     header   : not null Guiyom.Widget.Widget_Access;
     position : Positive;
     window   : Guiyom.Widget.Window.Handle) return Root_Popup_Access
  is
    view            : Guiyom.Widget.Menu_View.Menu_View_Access := null;
    panel           : Root_Popup_Access := null;
    header_retained : Boolean := False;
  begin
    if header.all not in Guiyom.Widget.Menu_Item_View.Object'class then
      raise Program_Error with
        "Guiyom.Widget.Menu_Bar: root popup requires a menu header";
    end if;

    header_retained := Guiyom.Widget.retain_live (header);
    if not header_retained then
      raise Program_Error with
        "Guiyom.Widget.Menu_Bar: root popup header is not alive";
    end if;

    view := Guiyom.Widget.Menu_View.create (owner.snapshot, position);
    panel := new Root_Popup;
    panel.owner    := owner;
    panel.position := position;
    panel.window   := window;

    -- Transfer the Menu_View to the popup child tree before transferring the
    -- independent header retain. This keeps every construction failure owned
    -- by exactly one cleanup path.
    panel.add_child (Guiyom.Widget.Widget_Access(view));
    panel.view := view;
    view := null;

    panel.header := header;
    header_retained := False;
    panel.set_visible (True);
    return panel;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.save_occurrence (primary, failure);

        if panel /= null and then view /= null then
          -- add_child may fail after structural attachment while refreshing
          -- resources or scheduling invalidation. Reobserve parent ownership
          -- before cleanup. If even that observation fails, ownership is
          -- ambiguous: quarantine the local alias rather than risk double-free.
          begin
            if view.get_parent = Guiyom.Widget.Widget_Access(panel) then
              view := null;
            end if;
          exception
            when others =>
              view := null;
          end;
        end if;

        if panel /= null then
          declare
            widget : Guiyom.Widget.Widget_Access :=
              Guiyom.Widget.Widget_Access(panel);
          begin
            begin
              Guiyom.Widget.destroy (widget);
              panel := null;
            exception
              when others =>
                null;
            end;
          end;
        end if;

        if view /= null then
          declare
            widget : Guiyom.Widget.Widget_Access :=
              Guiyom.Widget.Widget_Access(view);
          begin
            begin
              Guiyom.Widget.destroy (widget);
              view := null;
            exception
              when others =>
                null;
            end;
          end;
        end if;

        if header_retained then
          begin
            header_retained := False;
            Guiyom.Widget.release_live (header);
          exception
            when others =>
              null;
          end;
        end if;

        Ada.Exceptions.reraise_occurrence (primary);
      end;
  end create_root_popup;

  procedure retire_popup_if_owned
    (window : in out Guiyom.Widget.Window.Handle;
     owner  : Guiyom.Widget.Widget_Access)
  is
    state : Guiyom.Widget.Window.Presentation.Popup_Publication_State;
    available : Boolean := False;
  begin
    Guiyom.Widget.Window.Presentation.try_get_popup_publication_state
      (window, owner, state, available);
    if available and then state.is_current_owner then
      Guiyom.Widget.Window.Presentation.try_hide_popup_if_owned_by
        (window, owner, state.revision);
    end if;
  end retire_popup_if_owned;

  procedure publish_root_popup
    (owner    : not null Menu_Bar_Access;
     sender   : not null access Guiyom.Widget.Object'class;
     position : Positive;
     window   : in out Guiyom.Widget.Window.Handle)
  is
    owner_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(owner);
    header_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(sender);
    panel : Root_Popup_Access := null;
    abs_x : Guiyom.Coord;
    abs_y : Guiyom.Coord;

    procedure repair_after_published_failure is
    begin
      if record_popup_window (owner.all, window) then
        set_header_open (header_ref, True);
      else
        retire_popup_if_owned (window, owner_ref);
      end if;
    exception
      when others =>
        -- Popup_Published_Failure remains the primary result. Window owns the
        -- candidate, so this recovery path must never reclaim it a second time.
        null;
    end repair_after_published_failure;
  begin
    panel := create_root_popup (owner, header_ref, position, window);
    sender.get_absolute_position (abs_x, abs_y);

    Guiyom.Widget.Window.Presentation.show_popup
      (window,
       Guiyom.Widget.Widget_Access(panel),
       abs_x,
       abs_y + sender.get_height,
       owner_ref,
       dismiss_on_owner_press => False,
       trap_tab               => True,
       restore_focus          => True,
       focus_return_target    => header_ref);

    -- Ownership transferred at the Window publication linearization point.
    panel := null;

    declare
      admitted : Boolean := False;
    begin
      begin
        admitted := record_popup_window (owner.all, window);
      exception
        when others =>
          raise Guiyom.Widget.Window.Presentation.Popup_Published_Failure with
            "Guiyom.Widget.Menu_Bar: root publication committed before "
            & "owner-state recording failed";
      end;

      if not admitted then
        begin
          retire_popup_if_owned (window, owner_ref);
        exception
          when others =>
            raise Guiyom.Widget.Window.Presentation.Popup_Published_Failure with
              "Guiyom.Widget.Menu_Bar: root publication committed before "
              & "retired-owner cleanup failed";
        end;
        raise Program_Error with
          "Guiyom.Widget.Menu_Bar: owner retired after popup publication";
      end if;

      begin
        set_header_open (header_ref, True);
      exception
        when others =>
          raise Guiyom.Widget.Window.Presentation.Popup_Published_Failure with
            "Guiyom.Widget.Menu_Bar: root publication committed before "
            & "open-state publication failed";
      end;
    end;
  exception
    when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
      panel := null;
      repair_after_published_failure;
      raise;

    when others =>
      if panel /= null then
        declare
          widget : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(panel);
        begin
          Guiyom.Widget.destroy (widget);
          panel := null;
        end;
      end if;
      raise;
  end publish_root_popup;

  function root_popup_position
    (popup : not null Guiyom.Widget.Widget_Access;
     owner : not null Menu_Bar_Access) return Positive
  is
    root : Root_Popup_Access;
    position : Natural := 0;
    token : Guiyom.Widget.Lock_Token;
  begin
    if popup.all not in Root_Popup'class then
      raise Program_Error with
        "Guiyom.Widget.Menu_Bar: popup authority is not a root Menu popup";
    end if;

    root := Root_Popup_Access(popup);
    root.acquire (token);
    begin
      if root.owner /= owner or else root.position = 0 then
        raise Program_Error with
          "Guiyom.Widget.Menu_Bar: root popup provenance is inconsistent";
      end if;
      position := root.position;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return Positive(position);
  end root_popup_position;

  procedure retain_root_header
    (popup  : not null Guiyom.Widget.Widget_Access;
     owner  : not null Menu_Bar_Access;
     header : out Guiyom.Widget.Widget_Access)
  is
    root      : Root_Popup_Access;
    candidate : Guiyom.Widget.Widget_Access := null;
    token     : Guiyom.Widget.Lock_Token;
  begin
    header := null;
    if popup.all not in Root_Popup'class then
      raise Program_Error with
        "Guiyom.Widget.Menu_Bar: popup authority is not a root Menu popup";
    end if;

    root := Root_Popup_Access(popup);
    root.acquire (token);
    begin
      if root.owner /= owner or else root.position = 0 or else
         root.header = null
      then
        raise Program_Error with
          "Guiyom.Widget.Menu_Bar: root popup header provenance is inconsistent";
      end if;

      candidate := root.header;
      if not Guiyom.Widget.retain_live (candidate) then
        raise Program_Error with
          "Guiyom.Widget.Menu_Bar: active root header is not retainable";
      end if;
      header := candidate;
    exception
      when others =>
        Guiyom.Widget.release (token);
        if header /= null then
          Guiyom.Widget.release_live (header);
          header := null;
        end if;
        raise;
    end;
    Guiyom.Widget.release (token);
  end retain_root_header;

  procedure retain_root_view
    (popup : not null Guiyom.Widget.Widget_Access;
     owner : not null Menu_Bar_Access;
     view  : out Guiyom.Widget.Widget_Access)
  is
    root      : Root_Popup_Access;
    candidate : Guiyom.Widget.Widget_Access := null;
    token     : Guiyom.Widget.Lock_Token;
  begin
    view := null;
    if popup.all not in Root_Popup'class then
      raise Program_Error with
        "Guiyom.Widget.Menu_Bar: popup authority is not a root Menu popup";
    end if;

    root := Root_Popup_Access(popup);
    root.acquire (token);
    begin
      if root.owner /= owner or else root.position = 0 or else root.view = null then
        raise Program_Error with
          "Guiyom.Widget.Menu_Bar: root popup view provenance is inconsistent";
      end if;

      candidate := Guiyom.Widget.Widget_Access(root.view);
      if not Guiyom.Widget.retain_live (candidate) then
        raise Program_Error with
          "Guiyom.Widget.Menu_Bar: active root view is not retainable";
      end if;
      view := candidate;
    exception
      when others =>
        Guiyom.Widget.release (token);
        if view /= null then
          Guiyom.Widget.release_live (view);
          view := null;
        end if;
        raise;
    end;
    Guiyom.Widget.release (token);
  end retain_root_view;

  function snapshot_position_for_header_ordinal
    (self    : Object'class;
     ordinal : Positive) return Positive
  is
    seen : Natural := 0;
    count : constant Natural :=
      Guiyom.Menus.Snapshots.direct_child_count (self.snapshot, 0);
  begin
    for child_ordinal in 1 .. count loop
      declare
        index : constant Positive :=
          Guiyom.Menus.Snapshots.direct_child_position_at
            (self.snapshot, 0, Positive(child_ordinal));
      begin
        if Guiyom.Menus.Snapshots.kind_at (self.snapshot, index) =
             Guiyom.Menus.Submenu
        then
          seen := seen + 1;
          if seen = ordinal then
            return index;
          end if;
        end if;
      end;
    end loop;

    raise Program_Error with
      "Guiyom.Widget.Menu_Bar: header ordinal has no Snapshot position";
  end snapshot_position_for_header_ordinal;

  procedure retain_adjacent_header
    (self           : in out Object'class;
     current_header : not null Guiyom.Widget.Widget_Access;
     dir            : Guiyom.Widget.Focus.Direction;
     header         : out Guiyom.Widget.Widget_Access;
     ordinal        : out Natural)
  is
    row           : Guiyom.Widget.Widget_Access := null;
    current_index : Natural := 0;
    candidate     : Guiyom.Widget.Widget_Access := null;
    index         : Positive := 1;
    first         : Positive := 1;
    last          : Positive := 1;
    count         : Natural := 0;
    token         : Guiyom.Widget.Lock_Token;
  begin
    header  := null;
    ordinal := 0;

    if dir not in Guiyom.Widget.Focus.Next | Guiyom.Widget.Focus.Previous then
      raise Program_Error with
        "Guiyom.Widget.Menu_Bar: root movement requires Next or Previous";
    end if;

    self.acquire (token);
    begin
      if self.inner_row = null then
        raise Program_Error with
          "Guiyom.Widget.Menu_Bar: root movement requires a header row";
      end if;

      row := Guiyom.Widget.Widget_Access(self.inner_row);
      if row.children.is_empty then
        raise Program_Error with
          "Guiyom.Widget.Menu_Bar: root movement requires at least one header";
      end if;

      first := row.children.first_index;
      last  := row.children.last_index;
      count := Natural(row.children.length);

      for i in first .. last loop
        if row.children.element (i) = current_header then
          current_index := Natural(i);
          exit;
        end if;
      end loop;

      if current_index = 0 then
        raise Program_Error with
          "Guiyom.Widget.Menu_Bar: active root header is not in the header row";
      end if;

      index := Positive(current_index);
      for step in 1 .. count loop
        pragma Unreferenced (step);
        if dir = Guiyom.Widget.Focus.Next then
          index := (if index = last then first else index + 1);
        else
          index := (if index = first then last else index - 1);
        end if;

        candidate := row.children.element (index);
        if candidate /= null and then
           candidate.enabled and then
           candidate.is_visible and then
           candidate.is_focusable
        then
          if not Guiyom.Widget.retain_live (candidate) then
            raise Program_Error with
              "Guiyom.Widget.Menu_Bar: adjacent root header is not retainable";
          end if;
          header  := candidate;
          ordinal := Natural(index - first) + 1;
          exit;
        end if;
      end loop;
    exception
      when others =>
        Guiyom.Widget.release (token);
        if header /= null then
          Guiyom.Widget.release_live (header);
          header := null;
        end if;
        raise;
    end;
    Guiyom.Widget.release (token);
  end retain_adjacent_header;

  procedure focus_first_root_item
    (owner  : not null Menu_Bar_Access;
     window : in out Guiyom.Widget.Window.Handle)
  is
    owner_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(owner);
    popup : Guiyom.Widget.Widget_Access := null;
    view  : Guiyom.Widget.Widget_Access := null;
    state : Guiyom.Widget.Window.Presentation.Popup_Publication_State;
  begin
    Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
      (window, owner_ref, popup, state);
    if popup = null then
      if state.is_current_owner then
        raise Program_Error with
          "Guiyom.Widget.Menu_Bar: active root authority has no popup";
      end if;
      raise Program_Error with
        "Guiyom.Widget.Menu_Bar: root focus requires an active popup";
    end if;

    retain_root_view (popup, owner, view);
    Guiyom.Widget.Window.Presentation.advance_focus_within
      (window, view, Guiyom.Widget.Focus.First);

    Guiyom.Widget.release_live (view);
    view := null;
    Guiyom.Widget.release_live (popup);
    popup := null;
  exception
    when others =>
      if view /= null then
        Guiyom.Widget.release_live (view);
      end if;
      if popup /= null then
        Guiyom.Widget.release_live (popup);
      end if;
      raise;
  end focus_first_root_item;

  function handle_header_event
    (sender      : access Guiyom.Widget.Object'class;
     user_data   : System.Address;
     operation   : Header_Operation;
     focus_first : Boolean := False) return Boolean
  is
    position : constant Positive := to_position (user_data);
    owner_hold : Guiyom.Widget.Widget_Access := null;
    owner      : Menu_Bar_Access := null;
    popup      : Guiyom.Widget.Widget_Access := null;
    window     : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    state      : Guiyom.Widget.Window.Presentation.Popup_Publication_State;
    active     : Natural := 0;
    published  : Boolean := False;
    transfer_focus_from_old_popup : Boolean := False;
  begin
    retain_owner (sender, owner_hold);
    owner := Menu_Bar_Access(owner_hold);
    window := Guiyom.Widget.Window.find_owning_window
      (Guiyom.Widget.Widget_Access(sender));

    if window.is_null then
      if operation = Hot_Track_Root then
        Guiyom.Widget.release_live (owner_hold);
        owner_hold := null;
        return False;
      end if;
      raise Program_Error with "Menu_Bar popup requires an owning Window.";
    end if;

    Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
      (window, owner_hold, popup, state);

    if popup = null then
      if state.is_current_owner then
        raise Program_Error with
          "Guiyom.Widget.Menu_Bar: popup authority has no retained popup";
      end if;

      if operation = Hot_Track_Root then
        Guiyom.Widget.release_live (owner_hold);
        owner_hold := null;
        return False;
      end if;

      publish_root_popup (owner, sender, position, window);
      published := True;
    else
      active := Natural(root_popup_position (popup, owner));
      if operation = Hot_Track_Root and then active /= position then
        transfer_focus_from_old_popup :=
          Guiyom.Widget.Window.Presentation.focus_is_within (window, popup);
      end if;

      Guiyom.Widget.release_live (popup);
      popup := null;

      if operation = Open_Root then
        null;
      elsif active = position then
        if operation = Toggle_Root then
          Guiyom.Widget.Window.Presentation.hide_popup_if_owned_by
            (window, owner_hold, state.revision);
        end if;
      else
        publish_root_popup (owner, sender, position, window);
        published := True;
      end if;
    end if;

    if published and then transfer_focus_from_old_popup then
      begin
        window.request_widget_focus
          (Guiyom.Widget.Widget_Access(sender), show_indicator => False);
      exception
        when failure : others =>
          raise Guiyom.Widget.Window.Presentation.Popup_Published_Failure with
            "Guiyom.Widget.Menu_Bar: root publication committed before "
            & "pointer-switch focus transfer failed: "
            & Ada.Exceptions.exception_message (failure);
      end;
    end if;

    if focus_first then
      begin
        focus_first_root_item (owner, window);
      exception
        when failure : others =>
          if published then
            raise Guiyom.Widget.Window.Presentation.Popup_Published_Failure with
              "Guiyom.Widget.Menu_Bar: root publication committed before "
              & "first-item focus failed: "
              & Ada.Exceptions.exception_message (failure);
          end if;
          raise;
      end;
    end if;

    Guiyom.Widget.release_live (owner_hold);
    owner_hold := null;
    return True;
  exception
    when others =>
      if popup /= null then
        Guiyom.Widget.release_live (popup);
      end if;
      if owner_hold /= null then
        Guiyom.Widget.release_live (owner_hold);
      end if;
      raise;
  end handle_header_event;

  function move_active_root
    (sender : access Guiyom.Widget.Object'class;
     dir    : Guiyom.Widget.Focus.Direction) return Boolean
  is
    owner_hold    : Guiyom.Widget.Widget_Access := null;
    owner         : Menu_Bar_Access := null;
    popup         : Guiyom.Widget.Widget_Access := null;
    active_header : Guiyom.Widget.Widget_Access := null;
    target_header : Guiyom.Widget.Widget_Access := null;
    target_ordinal : Natural := 0;
    target_position : Positive := 1;
    state          : Guiyom.Widget.Window.Presentation.Popup_Publication_State;
    window         : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
  begin
    retain_owner (sender, owner_hold);
    owner := Menu_Bar_Access(owner_hold);
    window := Guiyom.Widget.Window.find_owning_window (owner_hold);
    if window.is_null then
      raise Program_Error with
        "Guiyom.Widget.Menu_Bar: root keyboard movement requires an owning Window";
    end if;

    Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
      (window, owner_hold, popup, state);
    if popup = null then
      if state.is_current_owner then
        raise Program_Error with
          "Guiyom.Widget.Menu_Bar: active root authority has no retained popup";
      end if;

      Guiyom.Widget.release_live (owner_hold);
      owner_hold := null;
      return False;
    end if;

    retain_root_header (popup, owner, active_header);
    Guiyom.Widget.release_live (popup);
    popup := null;

    retain_adjacent_header
      (owner.all, active_header, dir, target_header, target_ordinal);
    if target_header = null then
      Guiyom.Widget.release_live (active_header);
      active_header := null;
      Guiyom.Widget.release_live (owner_hold);
      owner_hold := null;
      return True;
    end if;

    if target_header = active_header then
      window.request_widget_focus (target_header);
    else
      target_position := snapshot_position_for_header_ordinal
        (owner.all, Positive(target_ordinal));
      begin
        publish_root_popup
          (owner, target_header, target_position, window);
      exception
        when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
          begin
            window.request_widget_focus (target_header);
          exception
            when others =>
              null;
          end;
          raise;
      end;

      begin
        window.request_widget_focus (target_header);
      exception
        when failure : others =>
          raise Guiyom.Widget.Window.Presentation.Popup_Published_Failure with
            "Guiyom.Widget.Menu_Bar: root switch publication committed before "
            & "header focus failed: "
            & Ada.Exceptions.exception_message (failure);
      end;
    end if;

    Guiyom.Widget.release_live (target_header);
    target_header := null;
    Guiyom.Widget.release_live (active_header);
    active_header := null;
    Guiyom.Widget.release_live (owner_hold);
    owner_hold := null;
    return True;
  exception
    when others =>
      if target_header /= null then
        Guiyom.Widget.release_live (target_header);
      end if;
      if active_header /= null then
        Guiyom.Widget.release_live (active_header);
      end if;
      if popup /= null then
        Guiyom.Widget.release_live (popup);
      end if;
      if owner_hold /= null then
        Guiyom.Widget.release_live (owner_hold);
      end if;
      raise;
  end move_active_root;

  function on_header_clicked
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address)
  return Boolean
  is
    pragma Unreferenced (ev);
  begin
    return handle_header_event
      (sender, user_data, operation => Toggle_Root);
  end on_header_clicked;

  function on_header_entered
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address)
  return Boolean
  is
    pragma Unreferenced (ev);
  begin
    return handle_header_event
      (sender, user_data, operation => Hot_Track_Root);
  end on_header_entered;

  function on_header_key_pressed
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address)
  return Boolean
  is
    key : constant Guiyom.Events.Standard_Key := ev.key.logical_key.standard;
  begin
    if not sender.is_focused then
      return False;
    end if;

    case key is
      when Guiyom.Events.Standard_Down =>
        return handle_header_event
          (sender,
           user_data,
           operation   => Open_Root,
           focus_first => True);

      when Guiyom.Events.Standard_Left =>
        return move_active_root (sender, Guiyom.Widget.Focus.Previous);

      when Guiyom.Events.Standard_Right =>
        return move_active_root (sender, Guiyom.Widget.Focus.Next);

      when others =>
        return False;
    end case;
  end on_header_key_pressed;

  function on_header_key_released
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address)
  return Boolean
  is
    key : constant Guiyom.Events.Standard_Key := ev.key.logical_key.standard;
  begin
    if not sender.is_focused then
      return False;
    end if;

    if key in Guiyom.Events.Standard_Enter | Guiyom.Events.Standard_Space then
      return handle_header_event
        (sender, user_data, operation => Open_Root);
    end if;
    return False;
  end on_header_key_released;

  procedure cleanup_failed_create (self : Menu_Bar_Access)
  is
    owned : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(self);
  begin
    begin
      Guiyom.Widget.destroy (owned);
    exception
      when others =>
        null;
    end;
  end cleanup_failed_create;

  function create (model : not null Guiyom.Menus.Menu_Model_Access)
     return Menu_Bar_Access
  is
    self       : constant Menu_Bar_Access := new Object;
    item_count : Natural;
  begin
    Guiyom.Menus.Snapshots.capture (self.snapshot, model);
    self.inner_row := Guiyom.Widget.Layout.Row.create;
    self.inner_row.set_spacing (0);
    self.inner_row.set_visible (True);

    item_count := Guiyom.Menus.Snapshots.direct_child_count (self.snapshot, 0);
    for child_ordinal in 1 .. item_count loop
      declare
        index : constant Positive :=
          Guiyom.Menus.Snapshots.direct_child_position_at
            (self.snapshot, 0, Positive(child_ordinal));
      begin
        if Guiyom.Menus.Snapshots.kind_at (self.snapshot, index) =
             Guiyom.Menus.Submenu
        then
          declare
            menu_header : constant
              Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access :=
                Guiyom.Widget.Menu_Item_View.create
                  (Guiyom.Menus.Snapshots.label_at (self.snapshot, index));
          begin
            menu_header.add_listener
              (Guiyom.Events.Mouse_Button_Press,
               on_header_clicked'unrestricted_access,
               to_address (index));
            menu_header.add_listener
              (Guiyom.Events.Mouse_Enter,
               on_header_entered'unrestricted_access,
               to_address (index));
            menu_header.add_listener
              (Guiyom.Events.Key_Press,
               on_header_key_pressed'unrestricted_access,
               to_address (index));
            menu_header.add_listener
              (Guiyom.Events.Key_Release,
               on_header_key_released'unrestricted_access,
               to_address (index));

            self.inner_row.add_child (Guiyom.Widget.Widget_Access(menu_header));
          end;
        end if;
      end;
    end loop;

    self.add_child (Guiyom.Widget.Widget_Access(self.inner_row));
    self.set_visible (True);
    return self;
  exception
    when others =>
      cleanup_failed_create (self);
      raise;
  end create;

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    parameters : constant Planning.Parameters :=
      Planning.resolve (self.get_theme, self.get_scales, self.border_policy);
  begin
    self.inner_row.measure
      (Planning.row_constraints (parameters, constraints));
    return Planning.measure
      (parameters, constraints, self.inner_row.get_measure_result);
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    parameters : constant Planning.Parameters :=
      Planning.resolve (self.get_theme, self.get_scales, self.border_policy);
  begin
    self.inner_row.arrange
      (Planning.row_rectangle
        (parameters, allocated_rect, self.inner_row.get_measure_result));
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    definition : constant Guiyom.Theme.Definition := self.get_theme;
    metrics    : constant Guiyom.Theme.Metrics := definition.metrics;
    palette    : constant Guiyom.Theme.Palette := definition.palette;
    scale      : constant Guiyom.Scale_Set := self.get_scales;
    border_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (Guiyom.Widget.resolve_border_width
           (self.border_policy,
            Guiyom.Extent'min (metrics.control_border_width, 1)),
         scale.display_scale);
  begin
    -- Called through Guiyom.Widget.draw, which already holds the widget lock
    -- token for the duration of this override.
    if not self.is_visible then return; end if;

    if self.width > 0 and then self.height > 0 then
      batch.commands.append (Guiyom.Render_Commands.Command'
        (action => Guiyom.Render_Commands.Rect,
         rx => 0, ry => 0, rw => self.width, rh => self.height,
         r_fill_color => palette.Surface,
         r_border_color => Guiyom.COLOR_TRANSPARENT, r_border_width => 0));
      batch.commands.append (Guiyom.Render_Commands.Command'
        (action => Guiyom.Render_Commands.Inset_Rect_Border,
         border_rect => (0, 0, self.width, self.height),
         border_color => Guiyom.Widget.resolve_border_color
           (self.border_policy, palette.Border),
         border_width => Guiyom.Coord
           (Guiyom.Widget.border_paint_width (self.border_policy, border_width))));
    end if;

    self.draw_visible_children (batch);
  end on_draw;

  overriding procedure on_destroying (self : in out Object)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    state : Guiyom.Widget.Window.Presentation.Popup_Publication_State;
    available : Boolean := False;
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      window := self.popup_window;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if not window.is_null then
      Guiyom.Widget.Window.Presentation.try_get_popup_publication_state
        (window, self_ref, state, available);
      if available and then state.is_current_owner then
        Guiyom.Widget.Window.Presentation.try_hide_popup_if_owned_by
          (window, self_ref, state.revision);
      end if;
    end if;

    self.acquire (token);
    begin
      self.popup_window := Guiyom.Widget.Window.NULL_HANDLE;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end on_destroying;

  overriding procedure on_finalize_owned_resources (self : in out Object) is
  begin
    Guiyom.Menus.Snapshots.clear (self.snapshot);
  end on_finalize_owned_resources;

end Guiyom.Widget.Menu_Bar;

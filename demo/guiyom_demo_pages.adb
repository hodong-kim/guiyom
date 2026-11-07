-- ============================================================================
-- guiyom_demo_pages.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Clair.Desktop;
with Clair.Status;
with Clair.System_Tray;
with Guiyom.Actions;
with Guiyom.Default_Runtime;
with Guiyom.Diagnostics;
with Guiyom.DnD;
with Guiyom.Display_Provider;
with Guiyom.Events;
with Guiyom.Fonts;
with Guiyom.Menus;
with Guiyom.Menus.Snapshots;
with Guiyom.Provider_Identity;
with Guiyom.Runtime;
with Guiyom.Session;
with Guiyom.Systray;
with Guiyom.Theme;
with Guiyom.Text_Document;
with Guiyom.Widget.About_Dialog;
with Guiyom.Widget.Button;
with Guiyom.Widget.Check_Box;
with Guiyom.Widget.Combo_Box;
with Guiyom.Widget.Context_Menu;
with Guiyom.Widget.Expander;
with Guiyom.Widget.Drag_Surface;
with Guiyom.Widget.File_Dialog;
with Guiyom.Widget.Image;
with Guiyom.Widget.Image_Button;
with Guiyom.Widget.Label;
with Guiyom.Widget.Layout.Column;
with Guiyom.Widget.Layout.Flow;
with Guiyom.Widget.Layout.Grid;
with Guiyom.Widget.Layout.Form;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.Layout.Stack;
with Guiyom.Widget.List_View;
with Guiyom.Widget.Frame;
with Guiyom.Widget.Hyperlink;
with Guiyom.Widget.Menu_Item_View;
with Guiyom.Widget.Menu_View;
with Guiyom.Widget.Progress_Bar;
with Guiyom.Widget.Radio_Button;
with Guiyom.Widget.Scroll;
with Guiyom.Widget.Scroll_Bar;
with Guiyom.Widget.Scroll_Viewport;
with Guiyom.Widget.Split_Pane;
with Guiyom.Widget.Switch;
with Guiyom.Widget.Tab_View;
with Guiyom.Widget.Text_Editor;
with Guiyom.Widget.Text_Field;
with Guiyom.Widget.Window;
with System;
with System.Address_To_Access_Conversions;
with Guiyom_Demo_Native_Path;

package body Guiyom_Demo_Pages is

  use Ada.Strings.Unbounded;
  use type Clair.Status.Code;
  use type Guiyom.Default_Runtime.Runtime_Access;
  use type Guiyom.Fonts.Semantic_Size;
  use type Guiyom.Fonts.Size_Mode;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Widget.File_Dialog.Completion_Kind;
  use type Guiyom.Widget.File_Dialog.Native_Path_Kind;
  use type Guiyom.Widget.Label.Label_Access;
  use type Guiyom.Widget.Progress_Bar.Amount;
  use type Guiyom.Widget.Progress_Bar.Progress_Bar_Access;
  use type Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access;
  use type Guiyom.Widget.Tab_View.Tab_View_Access;
  use type Guiyom.Text_Document.Status;
  use type Guiyom.Extent;

  PAGE_GAP : constant Guiyom.Extent := 12;
  TEXT_LOG_BYTE_LIMIT : constant Natural := 8 * 1024;
  BASIC_WEBSITE_URI   : constant String := "https://nimfsoft.com";

  package App_Conversions is new System.Address_To_Access_Conversions
    (Guiyom_Demo.App_Context);
  use type App_Conversions.Object_Pointer;
  use type Guiyom.Actions.Action_Access;
  use type Guiyom.Display_Provider.Provider_Access;
  use type Guiyom.Menus.Item_Kind;
  use type Guiyom.Menus.Menu_Model_Access;
  use type Guiyom.Widget.Layout.Stack.Stack_Access;

  function to_app (user_data : System.Address)
  return App_Conversions.Object_Pointer is
  begin
    return App_Conversions.to_pointer (user_data);
  end to_app;

  function on_dnd_start
    (sender : access Guiyom.Widget.Drag_Surface.Object'class;
     user_data : System.Address) return Guiyom.DnD.Offer
  is
    pragma Unreferenced (sender);
    app : constant App_Conversions.Object_Pointer := to_app(user_data);
  begin
    if app /= null and then app.dnd_status_label /= null then
      app.dnd_status_label.set_text
        ("DnD: dragging bounded UTF-8 text toward the target...");
    end if;
    return Guiyom.DnD.make_text_offer("Guiyom internal DnD");
  end on_dnd_start;

  function on_dnd_accept
    (sender : access Guiyom.Widget.Drag_Surface.Object'class;
     offer : Guiyom.DnD.Offer; user_data : System.Address) return Boolean
  is
    pragma Unreferenced (sender, user_data);
  begin
    return Guiyom.DnD.is_present(offer);
  end on_dnd_accept;

  procedure on_dnd_enter
    (sender : access Guiyom.Widget.Drag_Surface.Object'class;
     user_data : System.Address)
  is
    app : constant App_Conversions.Object_Pointer := to_app(user_data);
    changed : Boolean;
  begin
    sender.set_drag_over(True, changed);
    if changed and then app /= null and then app.dnd_status_label /= null then
      app.dnd_status_label.set_text
        ("DnD: target accepts the offer; release to drop.");
    end if;
  end on_dnd_enter;

  procedure on_dnd_leave
    (sender : access Guiyom.Widget.Drag_Surface.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (user_data);
    changed : Boolean;
  begin
    sender.set_drag_over(False, changed);
  end on_dnd_leave;

  function on_dnd_drop
    (sender : access Guiyom.Widget.Drag_Surface.Object'class;
     offer : Guiyom.DnD.Offer; user_data : System.Address) return Boolean
  is
    pragma Unreferenced (sender);
    app : constant App_Conversions.Object_Pointer := to_app(user_data);
  begin
    if app /= null and then app.dnd_status_label /= null then
      app.dnd_status_label.set_text("DnD drop accepted: " & Guiyom.DnD.text(offer));
    end if;
    return True;
  end on_dnd_drop;

  procedure on_dnd_finished
    (sender : access Guiyom.Widget.Drag_Surface.Object'class;
     result : Guiyom.DnD.Terminal_Result; user_data : System.Address)
  is
    pragma Unreferenced (sender);
    app : constant App_Conversions.Object_Pointer := to_app(user_data);
  begin
    if app = null or else app.dnd_status_label = null then return; end if;
    case result is
      when Guiyom.DnD.Dropped => null;
      when Guiyom.DnD.Rejected =>
        app.dnd_status_label.set_text
          ("DnD: drop rejected; drag from the source box to the target box.");
      when Guiyom.DnD.Cancelled =>
        app.dnd_status_label.set_text("DnD: drag cancelled.");
    end case;
  end on_dnd_finished;

  procedure refresh_tab_status (app : in out Guiyom_Demo.App_Context);

  procedure on_tab_selection_changed
    (sender    : access Guiyom.Widget.Tab_View.Object'class;
     user_data : System.Address)
  is
    pragma unreferenced (sender);
    owner : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if owner /= null then
      refresh_tab_status (owner.all);
    end if;
  end on_tab_selection_changed;

  function demo_tab_title (index : Positive) return String is
  begin
    case index is
      when 1 =>
        return "Focus & Input";
      when 2 =>
        return "Controls";
      when 3 =>
        return "Long Header Example";
      when others =>
        return "Tab" & index'image;
    end case;
  end demo_tab_title;

  function create_tab_page
    (name        : String;
     interactive : Boolean := False) return Guiyom.Widget.Widget_Access
  is
    page : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
    field : Guiyom.Widget.Text_Field.Text_Field_Access;
  begin
    page.set_spacing (8);
    page.set_padding ((left => 12, top => 12, right => 12, bottom => 12));
    page.add_child
      (Guiyom.Widget.Widget_Access
         (Guiyom.Widget.Label.create ("Tab page: " & name)));

    if interactive then
      page.add_child
        (Guiyom.Widget.Widget_Access
           (Guiyom.Widget.Label.create ("Tab input")));
      field := Guiyom.Widget.Text_Field.create ("");
      field.set_placeholder_text ("Focus me, type text, then switch tabs...");
      page.add_child (Guiyom.Widget.Widget_Access(field));
      page.add_child
        (Guiyom.Widget.Widget_Access
           (Guiyom.Widget.Button.create ("Focusable Button")));
    end if;

    return Guiyom.Widget.Widget_Access(page);
  end create_tab_page;

  procedure refresh_tab_status (app : in out Guiyom_Demo.App_Context)
  is
    count    : Natural;
    selected : Natural;
  begin
    if app.tab_view = null or else app.tab_status_label = null then
      return;
    end if;

    count := app.tab_view.get_page_count;
    selected := app.tab_view.get_selected_index;
    if selected = 0 then
      app.tab_status_label.set_text
        ("Tab View: pages=" & count'image & " selected=none");
    else
      app.tab_status_label.set_text
        ("Tab View: pages=" & count'image &
         " selected=" & selected'image &
         " title=" & app.tab_view.get_page_title (Positive(selected)));
    end if;
  end refresh_tab_status;

  procedure on_tab_first
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);
    app : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if app /= null and then app.tab_view /= null and then
       app.tab_view.get_page_count /= 0
    then
      app.tab_view.set_selected_index (1);
      refresh_tab_status (app.all);
    end if;
  end on_tab_first;

  procedure on_tab_last
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);
    app : constant App_Conversions.Object_Pointer := to_app (user_data);
    count : Natural;
  begin
    if app = null or else app.tab_view = null then
      return;
    end if;
    count := app.tab_view.get_page_count;
    if count /= 0 then
      app.tab_view.set_selected_index (Positive(count));
      refresh_tab_status (app.all);
    end if;
  end on_tab_last;

  procedure on_tab_rename
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);
    app : constant App_Conversions.Object_Pointer := to_app (user_data);
    selected : Natural;
  begin
    if app = null or else app.tab_view = null then
      return;
    end if;
    selected := app.tab_view.get_selected_index;
    if selected = 0 then
      return;
    end if;

    app.tab_long_title := not app.tab_long_title;
    app.tab_view.set_page_title
      (Positive(selected),
       (if app.tab_long_title then "Renamed Selected Tab With A Longer Title"
        else "Tab" & selected'image));
    refresh_tab_status (app.all);
  end on_tab_rename;

  procedure on_tab_toggle_tail
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);
    app : constant App_Conversions.Object_Pointer := to_app (user_data);
    detached : Guiyom.Widget.Widget_Access := null;
  begin
    if app = null or else app.tab_view = null then
      return;
    end if;

    if app.tab_dynamic_present then
      detached := app.tab_view.detach_page
        (Positive(app.tab_view.get_page_count));
      Guiyom.Widget.destroy (detached);
      app.tab_dynamic_present := False;
    else
      app.tab_view.add_page
        ("Dynamic Tail", create_tab_page ("Dynamic Tail", interactive => True));
      app.tab_dynamic_present := True;
    end if;
    refresh_tab_status (app.all);
  end on_tab_toggle_tail;

  procedure attach_new_child
    (parent : not null Guiyom.Widget.Widget_Access;
     child  : not null Guiyom.Widget.Widget_Access)
  is
  begin
    parent.add_child (child);
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
        owned   : Guiyom.Widget.Widget_Access := child;
      begin
        Ada.Exceptions.save_occurrence (primary, failure);
        begin
          if child.get_parent = parent then
            owned := null;
          end if;
        exception
          when others =>
            owned := null;
        end;
        if owned /= null then
          begin
            Guiyom.Widget.destroy (owned);
          exception
            when others =>
              null;
          end;
        end if;
        Ada.Exceptions.reraise_occurrence (primary);
      end;
  end attach_new_child;

  procedure add
    (page   : Guiyom.Widget.Layout.Column.Column_Access;
     widget : Guiyom.Widget.Widget_Access) is
  begin
    attach_new_child
      (Guiyom.Widget.Widget_Access(page), widget);
  end add;

  procedure add_title
    (page : Guiyom.Widget.Layout.Column.Column_Access;
     text : String) is
  begin
    add
      (page,
       Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create (text)));
  end add_title;

  procedure append_text_log
    (app      : in out Guiyom_Demo.App_Context;
     new_text : String)
  is
    scroll : Guiyom.Widget.Scroll.Context_Access;
    geom   : Guiyom.Rect;
  begin
    if app.text_log_label = null or else app.text_log_scroll = null then
      return;
    end if;

    app.text_log_buffer := app.text_log_buffer & new_text;
    if length (app.text_log_buffer) > TEXT_LOG_BYTE_LIMIT then
      declare
        current : constant String := to_string (app.text_log_buffer);
        cursor  : Natural :=
          current'First + current'Length - TEXT_LOG_BYTE_LIMIT;
      begin
        -- Keep complete recent event lines when possible.  The fallback tail
        -- is safe for this demo because all emitted key/pointer log text is
        -- ASCII; the fixed byte budget prevents historical work growth.
        while cursor <= current'Last and then current(cursor) /= ASCII.LF loop
          cursor := cursor + 1;
        end loop;

        if cursor <= current'Last then
          if cursor < current'Last then
            app.text_log_buffer :=
              to_unbounded_string (current(cursor + 1 .. current'Last));
          else
            app.text_log_buffer := Null_Unbounded_String;
          end if;
        else
          app.text_log_buffer :=
            to_unbounded_string
              (current
                 (current'Last - TEXT_LOG_BYTE_LIMIT + 1 .. current'Last));
        end if;
      end;
    end if;

    app.text_log_label.set_text (to_string (app.text_log_buffer));

    -- The explicit bottom-follow layout remains synchronous, but both text
    -- measurement and copied history are now bounded by TEXT_LOG_BYTE_LIMIT.
    geom := app.text_log_scroll.get_geometry;
    app.text_log_scroll.measure
      ((horizontal =>
          (minimum => 0,
           maximum => Guiyom.finite_limit (Guiyom.Extent(geom.width))),
        vertical =>
          (minimum => 0,
           maximum => Guiyom.finite_limit (Guiyom.Extent(geom.height)))));
    app.text_log_scroll.arrange (geom);

    scroll := app.text_log_scroll.get_vertical_scroll_context;
    scroll.set_offset (scroll.get_max_offset);
  end append_text_log;

  procedure on_basic_button
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);

    app : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if app = null or else app.basic_status_label = null then
      return;
    end if;

    app.basic_click_count := app.basic_click_count + 1;
    app.basic_status_label.set_text
      ("Semantic Button clicks:" & app.basic_click_count'image);
  end on_basic_button;

  procedure on_basic_hyperlink
    (sender    : access Guiyom.Widget.Hyperlink.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);
    app : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if app = null or else app.hyperlink_status_label = null then
      return;
    end if;

    declare
      status : constant Clair.Status.Code :=
        Clair.Desktop.open_web_uri (BASIC_WEBSITE_URI);
    begin
      if status = Clair.Status.OK then
        app.hyperlink_status_label.set_text
          ("Website handoff accepted: " & BASIC_WEBSITE_URI);
      else
        app.hyperlink_status_label.set_text
          ("Website handoff failed, status" & status'image);
      end if;
    end;
  end on_basic_hyperlink;

  procedure on_image_button
    (sender    : access Guiyom.Widget.Image_Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);

    app : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if app = null or else app.image_button_status_label = null then
      return;
    end if;

    app.image_button_click_count := app.image_button_click_count + 1;
    app.image_button_status_label.set_text
      ("Image Button activations:" & app.image_button_click_count'image);
  end on_image_button;

  function on_text_key
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    app : constant App_Conversions.Object_Pointer := to_app (user_data);
    pragma Unreferenced (sender);
  begin
    if app /= null then
      append_text_log
        (app.all,
         "[Key] " & ev.key.logical_key.standard'image &
         " value=" & ev.key.logical_key.value'image & ASCII.LF);
    end if;
    return False;
  end on_text_key;

  function on_text_mouse
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    app : constant App_Conversions.Object_Pointer := to_app (user_data);
    pragma Unreferenced (sender);
  begin
    if app /= null then
      append_text_log
        (app.all,
         "[Pointer] x=" & ev.button.x'image &
         " y=" & ev.button.y'image & ASCII.LF);
    end if;
    return False;
  end on_text_mouse;

  procedure refresh_progress (app : in out Guiyom_Demo.App_Context) is
    value : Guiyom.Widget.Progress_Bar.Progress;
  begin
    if app.progress_bar = null or else app.progress_label = null then
      return;
    end if;
    value := app.progress_bar.get_progress;
    app.progress_label.set_text
      ("Progress:" & value.completed'image & " /" & value.total'image);
  end refresh_progress;

  procedure on_progress_step
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);

    app : constant App_Conversions.Object_Pointer := to_app (user_data);
    value : Guiyom.Widget.Progress_Bar.Progress;
  begin
    if app = null or else app.progress_bar = null then
      return;
    end if;

    value := app.progress_bar.get_progress;
    if value.completed <= value.total - 10 then
      value.completed := value.completed + 10;
    else
      value.completed := value.total;
    end if;
    app.progress_bar.set_progress (value);
    refresh_progress (app.all);
  end on_progress_step;

  procedure on_progress_reset
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);

    app : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if app = null or else app.progress_bar = null then
      return;
    end if;
    app.progress_bar.set_progress ((completed => 0, total => 100));
    refresh_progress (app.all);
  end on_progress_reset;

  procedure on_scroll_midpoint
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);

    app : constant App_Conversions.Object_Pointer := to_app (user_data);
    state : Guiyom.Widget.Scroll.Snapshot;
    maximum_offset : Guiyom.Extent;
  begin
    if app = null then
      return;
    end if;

    state := app.manual_scroll.get_snapshot;
    maximum_offset :=
      (if state.content_extent <= state.viewport_extent then
         0
       else
         state.content_extent - state.viewport_extent);
    app.manual_scroll.set_offset (Guiyom.Coord(maximum_offset / 2));
  end on_scroll_midpoint;

  procedure on_stack_first
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);

    app : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if app /= null and then app.demo_stack /= null and then
       app.demo_stack_first /= null
    then
      app.demo_stack.set_visible_child (app.demo_stack_first);
    end if;
  end on_stack_first;

  procedure on_stack_second
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);

    app : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if app /= null and then app.demo_stack /= null and then
       app.demo_stack_second /= null
    then
      app.demo_stack.set_visible_child (app.demo_stack_second);
    end if;
  end on_stack_second;

  procedure on_about
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);

    app   : constant App_Conversions.Object_Pointer := to_app (user_data);
    about : Guiyom.Widget.Window.Handle;
  begin
    if app = null then
      return;
    end if;
    about := Guiyom.Widget.About_Dialog.create
      (context => app.win.get_session,
       transient_for => app.win,
       application_name => "Guiyom Feature Gallery",
       logo_path        => Guiyom_Demo_Native_Path.asset_file_name
         (app.asset_directory, "guiyom-logo.svg"),
       version          => "2026",
       description      => "Widget toolkit feature gallery",
       license_text     => Guiyom_Demo.DEMO_LICENSE_NOTICE,
       website_text     => "Nimfsoft",
       website_uri      => "https://nimfsoft.com");
    pragma Unreferenced (about);
  end on_about;

  FILE_DIALOG_PATH_SUMMARY_LIMIT : constant Natural := 96;

  function hex_digit (value : Natural) return Character is
  begin
    if value < 10 then
      return Character'Val (Character'Pos ('0') + value);
    end if;
    return Character'Val (Character'Pos ('A') + value - 10);
  end hex_digit;

  procedure append_path_piece
    (output    : in out Unbounded_String;
     piece     : String;
     truncated : in out Boolean)
  is
  begin
    if truncated then
      return;
    end if;
    if piece'Length > FILE_DIALOG_PATH_SUMMARY_LIMIT or else
       length (output) > FILE_DIALOG_PATH_SUMMARY_LIMIT - piece'Length
    then
      truncated := True;
      return;
    end if;
    append (output, piece);
  end append_path_piece;

  function file_dialog_path_summary
    (path : Guiyom.Widget.File_Dialog.Native_Path) return String
  is
    output    : Unbounded_String;
    truncated : Boolean := False;
  begin
    case Guiyom.Widget.File_Dialog.kind_of (path) is
      when Guiyom.Widget.File_Dialog.Posix_Bytes =>
        declare
          bytes : constant String :=
            Guiyom.Widget.File_Dialog.posix_bytes_of (path);
        begin
          for value of bytes loop
            declare
              byte : constant Natural := Character'Pos (value);
            begin
              if byte in 16#20# .. 16#7E# then
                append_path_piece (output, String'(1 => value), truncated);
              else
                append_path_piece
                  (output,
                   [1 => '\',
                    2 => 'x',
                    3 => hex_digit (byte / 16),
                    4 => hex_digit (byte mod 16)],
                   truncated);
              end if;
              exit when truncated;
            end;
          end loop;
        end;
        if truncated then
          append (output, "...");
        end if;
        return "POSIX " & to_string (output);

      when Guiyom.Widget.File_Dialog.Windows_UTF16 =>
        declare
          units : constant Wide_String :=
            Guiyom.Widget.File_Dialog.windows_units_of (path);
        begin
          for value of units loop
            declare
              unit : constant Natural := Wide_Character'Pos (value);
            begin
              if unit in 16#20# .. 16#7E# then
                append_path_piece
                  (output, String'(1 => Character'Val (unit)), truncated);
              else
                append_path_piece
                  (output,
                   [1 => '\',
                    2 => 'u',
                    3 => hex_digit ((unit / 16#1000#) mod 16),
                    4 => hex_digit ((unit / 16#100#) mod 16),
                    5 => hex_digit ((unit / 16#10#) mod 16),
                    6 => hex_digit (unit mod 16)],
                   truncated);
              end if;
              exit when truncated;
            end;
          end loop;
        end;
        if truncated then
          append (output, "...");
        end if;
        return "UTF-16 " & to_string (output);
    end case;
  end file_dialog_path_summary;

  procedure publish_file_dialog_completion
    (result    : Guiyom.Widget.File_Dialog.Completion;
     user_data : System.Address;
     operation : String)
  is
    app       : constant App_Conversions.Object_Pointer := to_app (user_data);
    update_ui : Boolean := False;
  begin
    if app = null then
      return;
    end if;

    app.file_dialog_activity.begin_completion (update_ui);
    if not update_ui then
      return;
    end if;

    begin
      if app.file_dialog_status_label /= null then
        if result.kind = Guiyom.Widget.File_Dialog.Cancelled then
          app.file_dialog_status_label.set_text
            (operation &
             ": Cancelled. Open another dialog to repeat the check.");
        else
          app.file_dialog_status_label.set_text
            (operation & ": Accepted " &
             file_dialog_path_summary (result.path));
        end if;
      end if;
    exception
      when others =>
        app.file_dialog_activity.end_completion;
        raise;
    end;
    app.file_dialog_activity.end_completion;
  end publish_file_dialog_completion;

  procedure on_open_file_completion
    (result    : Guiyom.Widget.File_Dialog.Completion;
     user_data : System.Address) is
  begin
    publish_file_dialog_completion (result, user_data, "Open File");
  end on_open_file_completion;

  procedure on_select_directory_completion
    (result    : Guiyom.Widget.File_Dialog.Completion;
     user_data : System.Address) is
  begin
    publish_file_dialog_completion (result, user_data, "Select Directory");
  end on_select_directory_completion;

  procedure on_save_file_completion
    (result    : Guiyom.Widget.File_Dialog.Completion;
     user_data : System.Address) is
  begin
    publish_file_dialog_completion (result, user_data, "Save File");
  end on_save_file_completion;

  procedure launch_file_dialog
    (app        : not null App_Conversions.Object_Pointer;
     mode       : Guiyom.Widget.File_Dialog.Mode;
     completion : not null Guiyom.Widget.File_Dialog.Completion_Handler;
     prompt     : String)
  is
    dialog  : Guiyom.Widget.Window.Handle;
    tracked : Boolean := False;
  begin
    if not app.file_dialog_activity.available then
      if app.file_dialog_status_label /= null then
        app.file_dialog_status_label.set_text
          ("A File Dialog is already active or the demo is shutting down.");
      end if;
      return;
    end if;

    if app.file_dialog_status_label /= null then
      app.file_dialog_status_label.set_text (prompt);
    end if;

    dialog := Guiyom.Widget.File_Dialog.create
      (parent            => app.win,
       dialog_mode       => mode,
       initial_directory => Guiyom_Demo_Native_Path.current_directory,
       completion        => completion,
       user_data         => App_Conversions.To_Address (app));

    app.file_dialog_activity.set_active (dialog, tracked);
    if not tracked and then not dialog.is_null then
      dialog.destroy;
    end if;
  end launch_file_dialog;

  procedure on_open_file_dialog
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);
    app : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if app /= null then
      launch_file_dialog
        (app,
         Guiyom.Widget.File_Dialog.Open_File,
         on_open_file_completion'Access,
         "Open: one click selects only; Open or Enter accepts; Cancel/Close cancels.");
    end if;
  end on_open_file_dialog;

  procedure on_select_directory_dialog
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);
    app : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if app /= null then
      launch_file_dialog
        (app,
         Guiyom.Widget.File_Dialog.Select_Directory,
         on_select_directory_completion'Access,
         "Select: navigate freely; no row + Select accepts the current directory.");
    end if;
  end on_select_directory_dialog;

  procedure on_save_file_dialog
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);
    app : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if app /= null then
      launch_file_dialog
        (app,
         Guiyom.Widget.File_Dialog.Save_File,
         on_save_file_completion'Access,
         "Save: existing name warns once; second Save accepts. No file is written.");
    end if;
  end on_save_file_dialog;

  procedure set_menu_status
    (user_data : System.Address;
     text      : String)
  is
    app : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if app /= null and then app.menu_status_label /= null then
      app.menu_status_label.set_text (text);
    end if;
  end set_menu_status;

  procedure on_menu_action (user_data : System.Address) is
  begin
    set_menu_status (user_data, "Action Item executed.");
  end on_menu_action;

  procedure on_nested_menu_action (user_data : System.Address) is
  begin
    set_menu_status (user_data, "Nested Action executed.");
  end on_nested_menu_action;

  procedure on_context_menu_action (user_data : System.Address) is
  begin
    set_menu_status (user_data, "Context Action executed.");
  end on_context_menu_action;

  procedure on_demo_action (user_data : System.Address)
  is
    app : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if app = null then
      return;
    end if;

    app.action_execution_count := app.action_execution_count + 1;
    if app.action_status_label /= null then
      app.action_status_label.set_text
        ("Action executions:" & app.action_execution_count'image);
    end if;
  end on_demo_action;

  procedure on_execute_demo_action
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);

    app : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if app /= null and then app.demo_action /= null then
      Guiyom.Actions.execute (app.demo_action.all);
    end if;
  end on_execute_demo_action;

  procedure refresh_snapshot_status
    (app : in out Guiyom_Demo.App_Context)
  is
    PREVIEW_ITEM_LIMIT  : constant Natural := 32;
    PREVIEW_LABEL_LIMIT : constant Natural := 64;

    snapshot      : Guiyom.Menus.Snapshots.Snapshot;
    count         : Natural := 0;
    preview_count : Natural := 0;
    text          : Unbounded_String;

    function label_text (index : Positive) return String is
      value : constant String :=
        Guiyom.Menus.Snapshots.label_at (snapshot, index);
    begin
      if value'length <= PREVIEW_LABEL_LIMIT then
        return value;
      end if;

      return value
        (value'first .. value'first + PREVIEW_LABEL_LIMIT - 4) & "...";
    end label_text;

    function item_text (index : Positive) return String is
      kind : constant Guiyom.Menus.Item_Kind :=
        Guiyom.Menus.Snapshots.kind_at (snapshot, index);
    begin
      case kind is
        when Guiyom.Menus.Action_Item | Guiyom.Menus.Submenu =>
          return label_text (index);
        when Guiyom.Menus.Separator =>
          return "[separator]";
      end case;
    end item_text;

    procedure append_item (index : Positive) is
    begin
      if length (text) /= 0 then
        append (text, ", ");
      end if;
      append (text, item_text (index));
    end append_item;

    procedure append_direct_children (parent : Positive) is
    begin
      for candidate in 1 .. preview_count loop
        declare
          index : constant Positive := Positive(candidate);
        begin
          if Guiyom.Menus.Snapshots.parent_position_at (snapshot, index) =
             Natural(parent)
          then
            append_item (index);
          end if;
        end;
      end loop;
    end append_direct_children;
  begin
    if app.snapshot_status_label = null or else app.top_model = null then
      return;
    end if;

    Guiyom.Menus.Snapshots.capture (snapshot, app.top_model);
    count := Guiyom.Menus.Snapshots.length (snapshot);
    preview_count := Natural'min (count, PREVIEW_ITEM_LIMIT);
    text := Null_Unbounded_String;

    for candidate in 1 .. preview_count loop
      declare
        index : constant Positive := Positive(candidate);
        kind  : constant Guiyom.Menus.Item_Kind :=
          Guiyom.Menus.Snapshots.kind_at (snapshot, index);
      begin
        if Guiyom.Menus.Snapshots.parent_position_at (snapshot, index) = 0 then
          append_item (index);
          if kind = Guiyom.Menus.Submenu then
            append_direct_children (index);
          end if;
        end if;
      end;
    end loop;

    if count > PREVIEW_ITEM_LIMIT then
      append (text, ", ...");
    end if;

    Guiyom.Menus.Snapshots.clear (snapshot);
    app.snapshot_status_label.set_text (to_string (text));
  exception
    when others =>
      begin
        Guiyom.Menus.Snapshots.clear (snapshot);
      exception
        when others =>
          null;
      end;
      app.snapshot_status_label.set_text ("Menu snapshot capture failed.");
  end refresh_snapshot_status;

  procedure refresh_framework_status
    (app : in out Guiyom_Demo.App_Context)
  is
    text     : Unbounded_String;
    display  : Guiyom.Display_Provider.Provider_Access;
    caps     : Guiyom.Display_Provider.Capabilities;
    identity : Guiyom.Provider_Identity.Provider_Id;
    diag     : Guiyom.Diagnostics.Snapshot;
  begin
    if app.framework_status_label = null then
      return;
    end if;

    if app.framework_refresh_count < Natural'last then
      app.framework_refresh_count := app.framework_refresh_count + 1;
    end if;

    if app.runtime = null then
      app.framework_status_label.set_text ("Runtime: unavailable");
      return;
    end if;

    text := to_unbounded_string
      ("Diagnostics refresh:" & app.framework_refresh_count'image &
       ASCII.LF &
       "Runtime state: " &
       Guiyom.Runtime.State'image (Guiyom.Runtime.get_state (app.runtime.all)) &
       ASCII.LF &
       "Runtime generation:" &
       Guiyom.Runtime.Generation'image
         (Guiyom.Runtime.get_generation (app.runtime.all)) &
       " | active Sessions:" &
       Guiyom.Runtime.get_active_session_count (app.runtime.all)'image &
       ASCII.LF &
       "Runtime faulted: " &
       Boolean'image (Guiyom.Runtime.has_fault (app.runtime.all)));

    display := Guiyom.Runtime.get_display_provider (app.runtime.all);
    if display /= null then
      caps := display.all.get_capabilities;
      identity := display.all.get_identity;
      text := text & ASCII.LF &
        "Display Provider ID: " &
        Guiyom.Provider_Identity.Identity_Word'image
          (Guiyom.Provider_Identity.high_word (identity)) & ":" &
        Guiyom.Provider_Identity.Identity_Word'image
          (Guiyom.Provider_Identity.low_word (identity)) & ASCII.LF &
        "Display caps windowed=" &
        Boolean'image (caps.supports_windowed_targets) &
        " headless=" & Boolean'image (caps.supports_headless_targets) &
        " remote=" & Boolean'image (caps.supports_remote_targets);
    end if;

    diag := Guiyom.Session.get_diagnostics_snapshot (app.session);
    text := text & ASCII.LF &
      "Session diagnostics epoch:" & diag.epoch_id'image &
      " saturated=" & Boolean'image (diag.saturated) & ASCII.LF &
      "Display crashes:" & diag.display_backend_crash_count'image &
      " callbacks:" & diag.display_callback_failure_count'image &
      " notifications:" & diag.display_notification_failure_count'image;

    app.framework_status_label.set_text (to_string (text));
    refresh_snapshot_status (app);
  end refresh_framework_status;

  procedure on_refresh_framework
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);

    app : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if app /= null then
      refresh_framework_status (app.all);
    end if;
  end on_refresh_framework;

  procedure set_tray_status_text
    (app  : in out Guiyom_Demo.App_Context;
     text : String) is
  begin
    if app.tray_status_label /= null then
      app.tray_status_label.set_text (text);
    end if;
  end set_tray_status_text;

  procedure set_tray_result
    (app          : in out Guiyom_Demo.App_Context;
     status       : Clair.Status.Code;
     success_text : String;
     failure_text : String) is
  begin
    if status = Clair.Status.OK then
      set_tray_status_text (app, success_text);
    else
      set_tray_status_text
        (app, failure_text & " (status code " &
         Ada.Strings.Fixed.trim (status'image, Ada.Strings.Both) & ").");
    end if;
  end set_tray_result;

  procedure on_tray_activation (user_data : System.Address)
  is
    app : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if app = null then
      return;
    end if;
    app.tray_activation_count := app.tray_activation_count + 1;
    set_tray_status_text
      (app.all,
       "Tray primary activations:" & app.tray_activation_count'image);
  end on_tray_activation;

  procedure on_tray_menu_action (user_data : System.Address)
  is
    app : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if app = null then
      return;
    end if;
    app.tray_menu_action_count := app.tray_menu_action_count + 1;
    set_tray_status_text
      (app.all,
       "Tray menu Action executions:" & app.tray_menu_action_count'image);
  end on_tray_menu_action;

  procedure on_tray_menu_hide (user_data : System.Address)
  is
    app : constant App_Conversions.Object_Pointer := to_app (user_data);
    status : Clair.Status.Code;
  begin
    if app = null or else not app.systray_ready then
      return;
    end if;
    status := Guiyom.Systray.set_visible (app.systray, False);
    set_tray_result
      (app.all, status, "Tray hidden from tray menu.",
       "Tray menu hide failed");
  end on_tray_menu_hide;

  procedure on_tray_show
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);

    app    : constant App_Conversions.Object_Pointer := to_app (user_data);
    status : Clair.Status.Code;
  begin
    if app = null or else not app.systray_ready then
      return;
    end if;

    status := Guiyom.Systray.set_status (app.systray, Clair.System_Tray.Active);
    if status = Clair.Status.OK then
      status := Guiyom.Systray.set_visible (app.systray, True);
    end if;
    set_tray_result (app.all, status, "Tray shown.", "Tray show failed");
  end on_tray_show;

  procedure on_tray_hide
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);

    app    : constant App_Conversions.Object_Pointer := to_app (user_data);
    status : Clair.Status.Code;
  begin
    if app = null or else not app.systray_ready then
      return;
    end if;

    status := Guiyom.Systray.set_visible (app.systray, False);
    if status = Clair.Status.OK then
      status := Guiyom.Systray.set_status (app.systray, Clair.System_Tray.Passive);
    end if;
    set_tray_result (app.all, status, "Tray hidden.", "Tray hide failed");
  end on_tray_hide;

  procedure on_tray_update
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);

    app    : constant App_Conversions.Object_Pointer := to_app (user_data);
    status : Clair.Status.Code;
  begin
    if app = null or else not app.systray_ready then
      return;
    end if;

    status := Guiyom.Systray.set_title
      (app.systray, "Guiyom Gallery Updated");
    if status = Clair.Status.OK then
      status := Guiyom.Systray.set_tooltip
        (app.systray, "Updated from the Framework demo page");
    end if;
    if status = Clair.Status.OK then
      status := Guiyom.Systray.set_status
        (app.systray, Clair.System_Tray.Needs_Attention);
    end if;
    set_tray_result (app.all, status, "Tray updated.", "Tray update failed");
  end on_tray_update;

  procedure initialize_systray (app : in out Guiyom_Demo.App_Context)
  is
    activation : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create
        ("Tray Activate", on_tray_activation'access, app'address);
    menu       : Guiyom.Menus.Menu_Model_Access := null;
    menu_action : Guiyom.Actions.Action_Access := null;
    hide_action : Guiyom.Actions.Action_Access := null;
    pixels      : Clair.System_Tray.Icon_RGBA_Bytes (1 .. 16 * 16 * 4);
    status      : Clair.Status.Code;
  begin
    status := Guiyom.Systray.initialize
      (app.systray, app.main_loop'unchecked_access, activation);
    if status = Clair.Status.OK then
      -- Publish teardown authority before releasing any local reference.  A
      -- later application-side failure must not hide an initialized tray from
      -- the top-level cleanup owner.
      app.systray_ready := True;
    end if;
    Guiyom.Actions.release (activation);
    if status /= Clair.Status.OK then
      set_tray_result
        (app, status, "System tray initialized.",
         "System tray initialization failed");
      return;
    end if;

    for pixel in 0 .. 16 * 16 - 1 loop
      pixels(pixel * 4 + 1) := 72;
      pixels(pixel * 4 + 2) := 166;
      pixels(pixel * 4 + 3) := 96;
      pixels(pixel * 4 + 4) := 255;
    end loop;

    status := Guiyom.Systray.set_title (app.systray, "Guiyom Gallery");
    if status = Clair.Status.OK then
      status := Guiyom.Systray.set_tooltip
        (app.systray, "Guiyom non-Widget system tray demo");
    end if;
    if status = Clair.Status.OK then
      status := Guiyom.Systray.set_icon_name
        (app.systray, "applications-graphics-symbolic");
    end if;
    if status = Clair.Status.OK then
      status := Guiyom.Systray.set_icon_rgba
        (app.systray, pixels, 16, 16);
    end if;

    menu := Guiyom.Menus.create;
    menu_action := Guiyom.Actions.create
      ("Record tray Action", on_tray_menu_action'access, app'address);
    hide_action := Guiyom.Actions.create
      ("Hide tray", on_tray_menu_hide'access, app'address);
    Guiyom.Menus.append_item (menu.all, "Record tray Action", menu_action);
    menu_action := null;
    Guiyom.Menus.append_separator (menu.all);
    Guiyom.Menus.append_item (menu.all, "Hide tray", hide_action);
    hide_action := null;

    if status = Clair.Status.OK then
      status := Guiyom.Systray.set_menu (app.systray, menu);
    end if;
    Guiyom.Menus.destroy (menu);

    if status = Clair.Status.OK then
      set_tray_status_text
        (app, "System tray ready. Use Show, Update, tray menu, and Hide.");
    else
      set_tray_result
        (app, status, "System tray ready.", "System tray setup failed");
    end if;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.save_occurrence (primary, failure);
        begin
          Guiyom.Actions.release (activation);
        exception
          when others => null;
        end;
        begin
          Guiyom.Actions.release (menu_action);
        exception
          when others => null;
        end;
        begin
          Guiyom.Actions.release (hide_action);
        exception
          when others => null;
        end;
        begin
          Guiyom.Menus.destroy (menu);
        exception
          when others => null;
        end;
        Ada.Exceptions.reraise_occurrence (primary);
      end;
  end initialize_systray;

  procedure build_overview_page (app : in out Guiyom_Demo.App_Context)
  is
    page : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
  begin
    page.set_spacing (PAGE_GAP);
    add_title (page, "Guiyom Feature Gallery");
    add_title
      (page,
       "Every implemented concrete public Widget is represented in this demo.");
    add_title
      (page,
       "Text Editor is shown separately as an explicit development-only pre-SDK page.");
    add_title
      (page,
       "Use the sidebar to inspect Widgets, layouts, models, Runtime state,");
    add_title
      (page,
       "Theme, Actions, Menus/Snapshots, and the optional system tray.");
    add_title (page, "");
    add_title
      (page,
       "Abstract bases are exercised through concrete descendants rather than");
    add_title
      (page,
       "instantiated artificially. The top Menu Bar and this Window are also");
    add_title (page, "part of the live coverage set.");

    app.pages(Guiyom_Demo.Overview_Page) := Guiyom.Widget.Widget_Access(page);
  end build_overview_page;

  procedure build_basics_page (app : in out Guiyom_Demo.App_Context)
  is
    page : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
    button_row : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    click_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Semantic Button");
    disabled_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Disabled Button");
    text_field_label : constant Guiyom.Widget.Label.Label_Access :=
      Guiyom.Widget.Label.create ("Primary Text Field");
    text_field : constant Guiyom.Widget.Text_Field.Text_Field_Access :=
      Guiyom.Widget.Text_Field.create ("");
    focus_field_label : constant Guiyom.Widget.Label.Label_Access :=
      Guiyom.Widget.Label.create ("Secondary Text Field");
    focus_field : constant Guiyom.Widget.Text_Field.Text_Field_Access :=
      Guiyom.Widget.Text_Field.create ("");
    hyperlink : constant Guiyom.Widget.Hyperlink.Hyperlink_Access :=
      Guiyom.Widget.Hyperlink.create
        ("Open Nimfsoft website: " & BASIC_WEBSITE_URI);
    log_row : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    log_scroll : constant Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access :=
      Guiyom.Widget.Scroll_Viewport.create;
    log_bar : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access;
  begin
    page.set_spacing (PAGE_GAP);
    button_row.set_spacing (8);

    add_title (page, "Basics: Label, Button, Text Field");
    add_title
      (page,
       "Buttons show enabled/disabled semantics; Text Field keeps a bounded " &
       "key/pointer log.");

    app.basic_status_label :=
      Guiyom.Widget.Label.create ("Semantic Button clicks: 0");
    app.hyperlink_status_label :=
      Guiyom.Widget.Label.create ("Website not opened yet.");
    click_button.set_click_handler (on_basic_button'access, app'address);
    disabled_button.set_enabled (False);
    button_row.add_child (Guiyom.Widget.Widget_Access(click_button));
    button_row.add_child (Guiyom.Widget.Widget_Access(disabled_button));

    text_field.set_placeholder_text ("Type here and test IME input...");
    focus_field.set_placeholder_text ("Second focus / composition target...");
    hyperlink.set_activation_handler
      (on_basic_hyperlink'access, app'address);
    text_field.add_listener
      (Guiyom.Events.Key_Press, on_text_key'access, app'address);
    text_field.add_listener
      (Guiyom.Events.Mouse_Button_Press, on_text_mouse'access, app'address);
    text_field.add_listener
      (Guiyom.Events.Mouse_Button_Release, on_text_mouse'access, app'address);

    app.text_log_buffer :=
      to_unbounded_string ("Waiting for Text Field input..." & ASCII.LF);
    app.text_log_label :=
      Guiyom.Widget.Label.create (to_string (app.text_log_buffer));
    app.text_log_scroll := log_scroll;
    log_scroll.add_child (Guiyom.Widget.Widget_Access(app.text_log_label));
    log_bar := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Vertical,
       log_scroll.get_vertical_scroll_context);
    log_row.add_child (Guiyom.Widget.Widget_Access(log_scroll));
    log_row.set_child_grow_weight (Guiyom.Widget.Widget_Access(log_scroll), 1);
    log_row.add_child (Guiyom.Widget.Widget_Access(log_bar));

    add (page, Guiyom.Widget.Widget_Access(button_row));
    add (page, Guiyom.Widget.Widget_Access(app.basic_status_label));
    add (page, Guiyom.Widget.Widget_Access(text_field_label));
    add (page, Guiyom.Widget.Widget_Access(text_field));
    add (page, Guiyom.Widget.Widget_Access(focus_field_label));
    add (page, Guiyom.Widget.Widget_Access(focus_field));
    add (page, Guiyom.Widget.Widget_Access(hyperlink));
    add (page, Guiyom.Widget.Widget_Access(app.hyperlink_status_label));
    add (page, Guiyom.Widget.Widget_Access(log_row));
    page.set_child_grow_weight (Guiyom.Widget.Widget_Access(log_row), 1);

    app.pages(Guiyom_Demo.Basics_Page) := Guiyom.Widget.Widget_Access(page);
  end build_basics_page;

  procedure build_text_editor_page (app : in out Guiyom_Demo.App_Context)
  is
    page : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
    title : constant Guiyom.Widget.Label.Label_Access :=
      Guiyom.Widget.Label.create ("Text Editor");
    description : constant Guiyom.Widget.Label.Label_Access :=
      Guiyom.Widget.Label.create
        ("Click the editor to focus it; viewport staging, typing, IME, " &
         "selection, and scrolling use the native input path.");
    sample_label : constant Guiyom.Widget.Label.Label_Access :=
      Guiyom.Widget.Label.create ("Sample: text-editor-sample.txt");
    editor_frame : constant Guiyom.Widget.Frame.Frame_Access :=
      Guiyom.Widget.Frame.create;
    editor_shell : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;

    document : Guiyom.Text_Document.Context;
    document_status : Guiyom.Text_Document.Status :=
      Guiyom.Text_Document.Invalid_State;
    native_path : constant Guiyom.Widget.File_Dialog.Native_Path :=
      app.asset_directory;
  begin
    page.set_spacing (8);
    editor_shell.set_padding
      ((left => 8, top => 8, right => 8, bottom => 8));

    title.set_font_size (Guiyom.Fonts.Large);
    title.set_font_weight (Guiyom.Fonts.Semi_Bold);
    description.set_font_size (Guiyom.Fonts.Small);
    sample_label.set_font_size (Guiyom.Fonts.Small);

    -- Establish one owned Widget subtree before filesystem/document work can
    -- fail. The page root is the only detached Widget owner until build_all
    -- transfers it to the already Window-owned content Stack.
    add (page, Guiyom.Widget.Widget_Access(title));
    add (page, Guiyom.Widget.Widget_Access(description));
    add (page, Guiyom.Widget.Widget_Access(sample_label));
    attach_new_child
      (Guiyom.Widget.Widget_Access(editor_frame),
       Guiyom.Widget.Widget_Access(editor_shell));
    add (page, Guiyom.Widget.Widget_Access(editor_frame));
    page.set_child_grow_weight
      (Guiyom.Widget.Widget_Access(editor_frame), 1);

    case Guiyom.Widget.File_Dialog.kind_of (native_path) is
      when Guiyom.Widget.File_Dialog.Posix_Bytes =>
        declare
          base : constant String :=
            Guiyom.Widget.File_Dialog.posix_bytes_of (native_path);
          sample_path : constant String :=
            base &
            (if base(base'Last) = '/' then "" else "/") &
            "text-editor-sample.txt";
        begin
          Guiyom.Text_Document.open_posix
            (document, sample_path, document_status);
        end;

      when Guiyom.Widget.File_Dialog.Windows_UTF16 =>
        declare
          base : constant Wide_String :=
            Guiyom.Widget.File_Dialog.windows_units_of (native_path);
          separator : constant Wide_Character :=
            Wide_Character'Val (16#5C#);
          sample_path : constant Wide_String :=
            base &
            (if base(base'Last) = separator
             then ""
             else Wide_String'(1 => separator)) &
            "text-editor-sample.txt";
        begin
          Guiyom.Text_Document.open_windows
            (document, sample_path, document_status);
        end;
    end case;

    if document_status /= Guiyom.Text_Document.Success then
      raise Program_Error with
        "Guiyom demo cannot open Text Editor sample: " &
        document_status'image;
    end if;

    app.text_editor := Guiyom.Widget.Text_Editor.create (document);
    attach_new_child
      (Guiyom.Widget.Widget_Access(editor_shell),
       Guiyom.Widget.Widget_Access(app.text_editor));
    editor_shell.set_child_grow_weight
      (Guiyom.Widget.Widget_Access(app.text_editor), 1);
    Guiyom.Text_Document.close (document);

    app.pages(Guiyom_Demo.Text_Editor_Page) :=
      Guiyom.Widget.Widget_Access(page);
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
        widget  : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(page);
      begin
        Ada.Exceptions.save_occurrence (primary, failure);
        if Guiyom.Text_Document.is_open (document) then
          begin
            Guiyom.Text_Document.close (document);
          exception
            when others => null;
          end;
        end if;
        begin
          Guiyom.Widget.destroy (widget);
        exception
          when others => null;
        end;
        app.text_editor := null;
        app.pages(Guiyom_Demo.Text_Editor_Page) := null;
        Ada.Exceptions.reraise_occurrence (primary);
      end;
  end build_text_editor_page;

  procedure build_selection_page (app : in out Guiyom_Demo.App_Context)
  is
    page : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
    toggle_row : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    check_a : constant Guiyom.Widget.Check_Box.Check_Box_Access :=
      Guiyom.Widget.Check_Box.create ("Check Box off");
    check_b : constant Guiyom.Widget.Check_Box.Check_Box_Access :=
      Guiyom.Widget.Check_Box.create ("Check Box on");
    switch_a : constant Guiyom.Widget.Switch.Switch_Access :=
      Guiyom.Widget.Switch.create ("Switch off");
    switch_b : constant Guiyom.Widget.Switch.Switch_Access :=
      Guiyom.Widget.Switch.create ("Switch on");
    radio_row : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    radio_a : constant Guiyom.Widget.Radio_Button.Radio_Button_Access :=
      Guiyom.Widget.Radio_Button.create
        ("Balanced", app.selection_radio_group'unchecked_access);
    radio_b : constant Guiyom.Widget.Radio_Button.Radio_Button_Access :=
      Guiyom.Widget.Radio_Button.create
        ("Efficiency", app.selection_radio_group'unchecked_access);
    radio_c : constant Guiyom.Widget.Radio_Button.Radio_Button_Access :=
      Guiyom.Widget.Radio_Button.create
        ("Performance", app.selection_radio_group'unchecked_access);
    combo : constant Guiyom.Widget.Combo_Box.Combo_Box_Access :=
      Guiyom.Widget.Combo_Box.create;
    expander : constant Guiyom.Widget.Expander.Expander_Access :=
      Guiyom.Widget.Expander.create ("Expander: Advanced Options");
    expander_content : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
    dnd_row : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    dnd_status : constant Guiyom.Widget.Label.Label_Access :=
      Guiyom.Widget.Label.create
        ("DnD: press the source, drag to the target, then release.");
    dnd_source : constant Guiyom.Widget.Drag_Surface.Drag_Surface_Access :=
      Guiyom.Widget.Drag_Surface.create("Drag source");
    dnd_target : constant Guiyom.Widget.Drag_Surface.Drag_Surface_Access :=
      Guiyom.Widget.Drag_Surface.create("Drop target");
  begin
    page.set_spacing (PAGE_GAP);
    toggle_row.set_spacing (12);
    radio_row.set_spacing (12);
    dnd_row.set_spacing (12);
    expander_content.set_spacing (6);
    app.dnd_status_label := dnd_status;
    dnd_source.set_handlers
      ((on_start => on_dnd_start'access,
        on_finished => on_dnd_finished'access, others => <>), app'Address);
    dnd_target.set_handlers
      ((on_accept => on_dnd_accept'access, on_enter => on_dnd_enter'access,
        on_leave => on_dnd_leave'access, on_drop => on_dnd_drop'access,
        others => <>), app'Address);

    add_title
      (page,
       "Selection: Check Box, Radio Button, Switch, Combo Box, Expander");

    check_b.set_checked (True);
    switch_b.set_checked (True);
    radio_a.set_checked (True);

    toggle_row.add_child (Guiyom.Widget.Widget_Access(check_a));
    toggle_row.add_child (Guiyom.Widget.Widget_Access(check_b));
    toggle_row.add_child (Guiyom.Widget.Widget_Access(switch_a));
    toggle_row.add_child (Guiyom.Widget.Widget_Access(switch_b));

    radio_row.add_child (Guiyom.Widget.Widget_Access(radio_a));
    radio_row.add_child (Guiyom.Widget.Widget_Access(radio_b));
    radio_row.add_child (Guiyom.Widget.Widget_Access(radio_c));

    combo.add_item ("System Default");
    combo.add_item ("English (US)");
    combo.add_item ("Korean");
    combo.add_item ("Japanese");

    expander_content.add_child
      (Guiyom.Widget.Widget_Access
         (Guiyom.Widget.Label.create ("Nested content is owned by Expander.")));
    expander_content.add_child
      (Guiyom.Widget.Widget_Access
         (Guiyom.Widget.Switch.create ("Developer Mode")));
    expander.set_content (Guiyom.Widget.Widget_Access(expander_content));

    add (page, Guiyom.Widget.Widget_Access(toggle_row));
    add (page, Guiyom.Widget.Widget_Access(radio_row));
    add (page, Guiyom.Widget.Widget_Access(combo));
    add (page, Guiyom.Widget.Widget_Access(expander));

    add_title (page, "Internal Drag and Drop (DND-02A)");
    dnd_row.add_child (Guiyom.Widget.Widget_Access(dnd_source));
    dnd_row.set_child_grow_weight (Guiyom.Widget.Widget_Access(dnd_source), 1);
    dnd_row.add_child (Guiyom.Widget.Widget_Access(dnd_target));
    dnd_row.set_child_grow_weight (Guiyom.Widget.Widget_Access(dnd_target), 1);
    add (page, Guiyom.Widget.Widget_Access(dnd_row));
    add (page, Guiyom.Widget.Widget_Access(dnd_status));

    app.pages(Guiyom_Demo.Selection_Page) := Guiyom.Widget.Widget_Access(page);
  end build_selection_page;

  procedure build_progress_scroll_page (app : in out Guiyom_Demo.App_Context)
  is
    page : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
    progress_buttons : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    step_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("+10");
    reset_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Reset");
    manual_row : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    manual_bar : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access;
    midpoint_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Set horizontal scroll to midpoint");
    scroll_row : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    scroll_viewport : constant Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access :=
      Guiyom.Widget.Scroll_Viewport.create;
    content : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
    vertical_bar : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access;
  begin
    page.set_spacing (PAGE_GAP);
    progress_buttons.set_spacing (8);
    manual_row.set_spacing (8);
    scroll_row.set_spacing (4);
    content.set_spacing (4);

    add_title (page, "Progress Bar and Scroll facilities");

    app.progress_bar := Guiyom.Widget.Progress_Bar.create;
    app.progress_bar.set_progress ((completed => 30, total => 100));
    app.progress_label := Guiyom.Widget.Label.create ("");
    refresh_progress (app);
    step_button.set_click_handler (on_progress_step'access, app'address);
    reset_button.set_click_handler (on_progress_reset'access, app'address);
    progress_buttons.add_child (Guiyom.Widget.Widget_Access(step_button));
    progress_buttons.add_child (Guiyom.Widget.Widget_Access(reset_button));

    app.manual_scroll.set_geometry
      (viewport_extent => 20,
       content_extent  => 100);
    app.manual_scroll.set_line_step (5);
    app.manual_scroll.set_offset (25);
    manual_bar := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Horizontal,
       app.manual_scroll'unchecked_access);
    midpoint_button.set_click_handler (on_scroll_midpoint'access, app'address);
    manual_row.add_child (Guiyom.Widget.Widget_Access(manual_bar));
    manual_row.set_child_grow_weight
      (Guiyom.Widget.Widget_Access(manual_bar), 1);
    manual_row.add_child (Guiyom.Widget.Widget_Access(midpoint_button));

    for index in 1 .. 30 loop
      content.add_child
        (Guiyom.Widget.Widget_Access
           (Guiyom.Widget.Label.create
              ("Scrollable content row" & index'image)));
    end loop;
    scroll_viewport.add_child (Guiyom.Widget.Widget_Access(content));
    vertical_bar := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Vertical,
       scroll_viewport.get_vertical_scroll_context);
    scroll_row.add_child (Guiyom.Widget.Widget_Access(scroll_viewport));
    scroll_row.set_child_grow_weight
      (Guiyom.Widget.Widget_Access(scroll_viewport), 1);
    scroll_row.add_child (Guiyom.Widget.Widget_Access(vertical_bar));

    add (page, Guiyom.Widget.Widget_Access(app.progress_label));
    add (page, Guiyom.Widget.Widget_Access(app.progress_bar));
    add (page, Guiyom.Widget.Widget_Access(progress_buttons));
    add_title (page, "Standalone horizontal Scroll_Bar + Scroll.Context");
    add (page, Guiyom.Widget.Widget_Access(manual_row));
    add_title (page, "Scroll_Viewport with bound vertical Scroll_Bar");
    add (page, Guiyom.Widget.Widget_Access(scroll_row));
    page.set_child_grow_weight (Guiyom.Widget.Widget_Access(scroll_row), 1);

    app.pages(Guiyom_Demo.Progress_Scroll_Page) :=
      Guiyom.Widget.Widget_Access(page);
  end build_progress_scroll_page;

  procedure build_list_page (app : in out Guiyom_Demo.App_Context)
  is
    page : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
    row : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    list : constant Guiyom.Widget.List_View.List_View_Access :=
      Guiyom.Widget.List_View.create (app.adapter'unchecked_access, 36);
    scroll_bar : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access;
    frame : constant Guiyom.Widget.Frame.Frame_Access :=
      Guiyom.Widget.Frame.create;
  begin
    page.set_spacing (PAGE_GAP);
    add_title (page, "Virtualized List View: 10,000 rows");
    add_title
      (page,
       "Only visible rows are materialized through the List_Adapter.");

    scroll_bar := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Vertical, list.get_vertical_scroll_context);
    -- The application chooses one enclosing Frame. Hidden keeps the bar's
    -- thumb clearance while suppressing its own chrome outline group.
    scroll_bar.set_border_policy
      ((display => Guiyom.Widget.Border_Hidden,
        width => (source => Guiyom.Widget.Theme_Border),
        color => (source => Guiyom.Widget.Theme_Border)));
    row.add_child (Guiyom.Widget.Widget_Access(list));
    row.set_child_grow_weight (Guiyom.Widget.Widget_Access(list), 1);
    row.add_child (Guiyom.Widget.Widget_Access(scroll_bar));
    frame.add_child (Guiyom.Widget.Widget_Access(row));
    add (page, Guiyom.Widget.Widget_Access(frame));
    page.set_child_grow_weight (Guiyom.Widget.Widget_Access(frame), 1);

    app.pages(Guiyom_Demo.List_Page) := Guiyom.Widget.Widget_Access(page);
  end build_list_page;

  procedure build_images_page (app : in out Guiyom_Demo.App_Context)
  is
    viewport : constant Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access :=
      Guiyom.Widget.Scroll_Viewport.create
        (horizontal => Guiyom.Widget.Scroll_Viewport.Constrained,
         vertical   => Guiyom.Widget.Scroll_Viewport.Scrollable);
    page : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
    flow : constant Guiyom.Widget.Layout.Flow.Flow_Access :=
      Guiyom.Widget.Layout.Flow.create;
    image_button_row : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    png_button : constant Guiyom.Widget.Image_Button.Image_Button_Access :=
      Guiyom.Widget.Image_Button.create
        (Guiyom_Demo_Native_Path.asset_file_name
           (app.asset_directory, "sample.png"), 32);
    svg_button : constant Guiyom.Widget.Image_Button.Image_Button_Access :=
      Guiyom.Widget.Image_Button.create
        (Guiyom_Demo_Native_Path.asset_file_name
           (app.asset_directory, "guiyom-logo.svg"), 32);
    disabled_svg_button : constant
      Guiyom.Widget.Image_Button.Image_Button_Access :=
      Guiyom.Widget.Image_Button.create
        (Guiyom_Demo_Native_Path.asset_file_name
           (app.asset_directory, "guiyom-logo.svg"), 32);
    stretch_col : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
    fit_col : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
    fill_col : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
    stretch_image : constant Guiyom.Widget.Image.Image_Access :=
      Guiyom.Widget.Image.create
        (Guiyom_Demo_Native_Path.asset_file_name
           (app.asset_directory, "guiyom-logo.svg"));
    fit_image : constant Guiyom.Widget.Image.Image_Access :=
      Guiyom.Widget.Image.create
        (Guiyom_Demo_Native_Path.asset_file_name
           (app.asset_directory, "guiyom-logo.svg"));
    fill_image : constant Guiyom.Widget.Image.Image_Access :=
      Guiyom.Widget.Image.create
        (Guiyom_Demo_Native_Path.asset_file_name
           (app.asset_directory, "guiyom-logo.svg"));
    viewport_policy : constant Guiyom.Size_Policy :=
      Guiyom.preferred_size (240, 180);
  begin
    page.set_spacing (PAGE_GAP);
    flow.set_spacing (12);
    image_button_row.set_spacing (12);
    stretch_col.set_spacing (6);
    fit_col.set_spacing (6);
    fill_col.set_spacing (6);

    add_title (page, "Images: scaling modes and Flow wrapping");
    add_title (page, "Image Buttons: PNG, SVG, disabled SVG");
    add (page, Guiyom.Widget.Widget_Access
      (Guiyom.Widget.Label.create
        ("32-unit content; compact circular face plus bounded relief.")));

    app.image_button_status_label :=
      Guiyom.Widget.Label.create ("Image Button activations: 0");
    png_button.set_tooltip_text
      ("Opaque PNG Image Button; aspect-fit inside the circular face.");
    svg_button.set_tooltip_text
      ("SVG Image Button; activate by pointer or keyboard.");
    disabled_svg_button.set_tooltip_text
      ("Disabled SVG Image Button; compare disabled presentation.");
    png_button.set_click_handler (on_image_button'access, app'address);
    svg_button.set_click_handler (on_image_button'access, app'address);
    disabled_svg_button.set_enabled (False);
    image_button_row.add_child (Guiyom.Widget.Widget_Access(png_button));
    image_button_row.add_child (Guiyom.Widget.Widget_Access(svg_button));
    image_button_row.add_child
      (Guiyom.Widget.Widget_Access(disabled_svg_button));
    add (page, Guiyom.Widget.Widget_Access(image_button_row));
    add (page, Guiyom.Widget.Widget_Access(app.image_button_status_label));

    stretch_image.set_scaling_mode (Guiyom.Widget.Image.Stretch);
    fit_image.set_scaling_mode (Guiyom.Widget.Image.Aspect_Fit);
    fill_image.set_scaling_mode (Guiyom.Widget.Image.Aspect_Fill);

    -- Keep all three scaling modes in the same bounded 4:3 viewport so the
    -- source image aspect ratio, rather than unrelated page growth, is what
    -- distinguishes Stretch, Aspect_Fit, and Aspect_Fill.
    stretch_image.set_size_policy (viewport_policy);
    fit_image.set_size_policy (viewport_policy);
    fill_image.set_size_policy (viewport_policy);

    stretch_col.add_child
      (Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create ("Stretch")));
    stretch_col.add_child (Guiyom.Widget.Widget_Access(stretch_image));

    fit_col.add_child
      (Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create ("Aspect Fit")));
    fit_col.add_child (Guiyom.Widget.Widget_Access(fit_image));

    fill_col.add_child
      (Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create ("Aspect Fill")));
    fill_col.add_child (Guiyom.Widget.Widget_Access(fill_image));

    flow.add_child (Guiyom.Widget.Widget_Access(stretch_col));
    flow.add_child (Guiyom.Widget.Widget_Access(fit_col));
    flow.add_child (Guiyom.Widget.Widget_Access(fill_col));

    add (page, Guiyom.Widget.Widget_Access(flow));

    viewport.add_child (Guiyom.Widget.Widget_Access(page));
    app.pages(Guiyom_Demo.Images_Page) := Guiyom.Widget.Widget_Access(viewport);
  end build_images_page;

  procedure build_layouts_page (app : in out Guiyom_Demo.App_Context)
  is
    viewport : constant Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access :=
      Guiyom.Widget.Scroll_Viewport.create
        (horizontal => Guiyom.Widget.Scroll_Viewport.Constrained,
         vertical   => Guiyom.Widget.Scroll_Viewport.Scrollable);
    page : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
    row_demo : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    column_demo : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
    grid : constant Guiyom.Widget.Layout.Grid.Grid_Access :=
      Guiyom.Widget.Layout.Grid.create;
    form : constant Guiyom.Widget.Layout.Form.Form_Access :=
      Guiyom.Widget.Layout.Form.create;
    form_combo : constant Guiyom.Widget.Combo_Box.Combo_Box_Access :=
      Guiyom.Widget.Combo_Box.create;
    stack_controls : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    first_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Show Stack A");
    second_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Show Stack B");
    horizontal_split : constant Guiyom.Widget.Split_Pane.Split_Pane_Access :=
      Guiyom.Widget.Split_Pane.create
        (Guiyom.Widget.Split_Pane.Horizontal, 180);
    vertical_split : constant Guiyom.Widget.Split_Pane.Split_Pane_Access :=
      Guiyom.Widget.Split_Pane.create
        (Guiyom.Widget.Split_Pane.Vertical, 64);
    frame_demo : constant Guiyom.Widget.Frame.Frame_Access :=
      Guiyom.Widget.Frame.create;
    frame_content : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
  begin
    page.set_spacing (PAGE_GAP);
    row_demo.set_spacing (6);
    column_demo.set_spacing (4);
    grid.set_spacing (4);
    stack_controls.set_spacing (6);

    add_title (page,
      "Layouts: Row, Column, Form, Grid, Stack, Split Pane, Frame");

    frame_content.set_padding
      ((left => 8, top => 8, right => 8, bottom => 8));
    frame_content.add_child
      (Guiyom.Widget.Widget_Access
         (Guiyom.Widget.Label.create
            ("Frame: one-child inset decoration container")));
    frame_demo.add_child (Guiyom.Widget.Widget_Access(frame_content));
    add (page, Guiyom.Widget.Widget_Access(frame_demo));

    for index in 1 .. 3 loop
      row_demo.add_child
        (Guiyom.Widget.Widget_Access
           (Guiyom.Widget.Button.create ("Row" & index'image)));
    end loop;
    add (page, Guiyom.Widget.Widget_Access(row_demo));

    column_demo.add_child
      (Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create ("Column A")));
    column_demo.add_child
      (Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create ("Column B")));
    add (page, Guiyom.Widget.Widget_Access(column_demo));

    form.set_spacing (8);
    form.add_cell (Guiyom.Widget.Widget_Access
      (Guiyom.Widget.Label.create ("Name")), 1,
        Guiyom.Widget.Layout.Form.Label_Cell);
    form.add_cell (Guiyom.Widget.Widget_Access
      (Guiyom.Widget.Text_Field.create ("Example")), 1,
        Guiyom.Widget.Layout.Form.Value_Cell);
    form.add_cell (Guiyom.Widget.Widget_Access
      (Guiyom.Widget.Label.create ("Synchronization mode")), 2,
        Guiyom.Widget.Layout.Form.Label_Cell);
    form_combo.add_item ("Automatic");
    form_combo.add_item ("Manual");
    form.add_cell (Guiyom.Widget.Widget_Access(form_combo), 2,
      Guiyom.Widget.Layout.Form.Value_Cell);
    add (page, Guiyom.Widget.Widget_Access(form));

    for row in 1 .. 2 loop
      grid.set_row_weight (row, 1);
    end loop;
    for column in 1 .. 3 loop
      grid.set_column_weight (column, 1);
    end loop;
    for row in 1 .. 2 loop
      for column in 1 .. 3 loop
        grid.add_cell
          (Guiyom.Widget.Widget_Access
             (Guiyom.Widget.Button.create
                ("G" & row'image & "," & column'image)),
           row,
           column);
      end loop;
    end loop;
    add (page, Guiyom.Widget.Widget_Access(grid));

    app.demo_stack := Guiyom.Widget.Layout.Stack.create;
    app.demo_stack_first :=
      Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Button.create ("Stack child A is visible"));
    app.demo_stack_second :=
      Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Button.create ("Stack child B is visible"));
    app.demo_stack.add_child (app.demo_stack_first);
    app.demo_stack.add_child (app.demo_stack_second);
    app.demo_stack.set_visible_child (app.demo_stack_first);

    first_button.set_click_handler (on_stack_first'access, app'address);
    second_button.set_click_handler (on_stack_second'access, app'address);
    stack_controls.add_child (Guiyom.Widget.Widget_Access(first_button));
    stack_controls.add_child (Guiyom.Widget.Widget_Access(second_button));
    add (page, Guiyom.Widget.Widget_Access(stack_controls));
    add (page, Guiyom.Widget.Widget_Access(app.demo_stack));

    add_title
      (page,
       "Split Pane: drag the divider; click it, then use arrow keys");

    horizontal_split.set_size_policy (Guiyom.preferred_size (520, 96));
    horizontal_split.set_tooltip_text
      ("Horizontal Split Pane: drag divider or use Left/Right while focused.");
    horizontal_split.add_child
      (Guiyom.Widget.Widget_Access
         (Guiyom.Widget.Button.create ("Horizontal leading pane")));
    horizontal_split.add_child
      (Guiyom.Widget.Widget_Access
         (Guiyom.Widget.Button.create ("Horizontal trailing pane")));
    add (page, Guiyom.Widget.Widget_Access(horizontal_split));

    vertical_split.set_size_policy (Guiyom.preferred_size (520, 144));
    vertical_split.set_tooltip_text
      ("Vertical Split Pane: drag divider or use Up/Down while focused.");
    vertical_split.add_child
      (Guiyom.Widget.Widget_Access
         (Guiyom.Widget.Button.create ("Vertical leading pane")));
    vertical_split.add_child
      (Guiyom.Widget.Widget_Access
         (Guiyom.Widget.Button.create ("Vertical trailing pane")));
    add (page, Guiyom.Widget.Widget_Access(vertical_split));

    viewport.add_child (Guiyom.Widget.Widget_Access(page));
    app.pages(Guiyom_Demo.Layouts_Page) := Guiyom.Widget.Widget_Access(viewport);
  end build_layouts_page;

  procedure build_menus_dialogs_page (app : in out Guiyom_Demo.App_Context)
  is
    viewport : constant Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access :=
      Guiyom.Widget.Scroll_Viewport.create
        (horizontal => Guiyom.Widget.Scroll_Viewport.Constrained,
         vertical   => Guiyom.Widget.Scroll_Viewport.Scrollable);
    page : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
    preview : Guiyom.Widget.Menu_View.Menu_View_Access;
    preview_row : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    item_view : constant Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access :=
      Guiyom.Widget.Menu_Item_View.create ("Standalone Menu_Item_View");
    context_target : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Right-click for Context Menu");
    about_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Open About Dialog");
    file_dialog_row : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    open_file_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Open File");
    select_directory_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Select Directory");
    save_file_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Save File");
    submenu : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
    action : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create ("Menu Action", on_menu_action'access, app'address);
    nested_action : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create
        ("Nested Action", on_nested_menu_action'access, app'address);
    context_action : Guiyom.Actions.Action_Access :=
      Guiyom.Actions.create
        ("Context Action", on_context_menu_action'access, app'address);
  begin
    page.set_spacing (PAGE_GAP);
    file_dialog_row.set_spacing (8);

    -- Own the complete static Widget skeleton before Menu/Action publication.
    attach_new_child
      (Guiyom.Widget.Widget_Access(viewport),
       Guiyom.Widget.Widget_Access(page));
    add_title
      (page, "Menu Bar, Menu View, Menu Item, Context Menu, About and File Dialogs");
    add_title
      (page,
       "The application Menu_Bar is visible at the top of every page.");

    app.menu_status_label := Guiyom.Widget.Label.create
      ("Activate a menu Action or open the About dialog.");
    add (page, Guiyom.Widget.Widget_Access(app.menu_status_label));
    add (page, Guiyom.Widget.Widget_Access(preview_row));
    add (page, Guiyom.Widget.Widget_Access(item_view));
    add (page, Guiyom.Widget.Widget_Access(context_target));
    add (page, Guiyom.Widget.Widget_Access(about_button));
    add_title (page, "File Dialog manual QA");

    attach_new_child
      (Guiyom.Widget.Widget_Access(file_dialog_row),
       Guiyom.Widget.Widget_Access(open_file_button));
    attach_new_child
      (Guiyom.Widget.Widget_Access(file_dialog_row),
       Guiyom.Widget.Widget_Access(select_directory_button));
    attach_new_child
      (Guiyom.Widget.Widget_Access(file_dialog_row),
       Guiyom.Widget.Widget_Access(save_file_button));
    add (page, Guiyom.Widget.Widget_Access(file_dialog_row));

    app.file_dialog_status_label := Guiyom.Widget.Label.create
      ("File Dialog QA uses the current directory. Resize, navigate, Cancel/Close, repeat.");
    add (page, Guiyom.Widget.Widget_Access(app.file_dialog_status_label));

    app.preview_menu := Guiyom.Menus.create;
    Guiyom.Menus.append_item (app.preview_menu.all, "Action Item", action);
    action := null;
    Guiyom.Menus.append_separator (app.preview_menu.all);
    Guiyom.Menus.append_item (submenu.all, "Nested Action", nested_action);
    nested_action := null;
    Guiyom.Menus.append_submenu (app.preview_menu.all, "Submenu", submenu);
    submenu := null;
    preview := Guiyom.Widget.Menu_View.create (app.preview_menu);
    attach_new_child
      (Guiyom.Widget.Widget_Access(preview_row),
       Guiyom.Widget.Widget_Access(preview));

    app.ctx_menu := Guiyom.Menus.create;
    Guiyom.Menus.append_item (app.ctx_menu.all, "Context Action", context_action);
    context_action := null;
    Guiyom.Menus.append_separator (app.ctx_menu.all);
    Guiyom.Menus.append_item (app.ctx_menu.all, "Inert Item", null);
    Guiyom.Widget.Context_Menu.attach
      (app.ctx_menu_attachment,
       Guiyom.Widget.Widget_Access(context_target),
       app.ctx_menu);

    about_button.set_click_handler (on_about'access, app'address);
    open_file_button.set_click_handler
      (on_open_file_dialog'access, app'address);
    select_directory_button.set_click_handler
      (on_select_directory_dialog'access, app'address);
    save_file_button.set_click_handler
      (on_save_file_dialog'access, app'address);

    app.pages(Guiyom_Demo.Menus_Dialogs_Page) :=
      Guiyom.Widget.Widget_Access(viewport);
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
        widget  : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(viewport);
      begin
        Ada.Exceptions.save_occurrence (primary, failure);
        begin
          Guiyom.Widget.Context_Menu.detach (app.ctx_menu_attachment);
        exception
          when others => null;
        end;
        begin
          Guiyom.Widget.destroy (widget);
        exception
          when others => null;
        end;
        begin
          Guiyom.Actions.release (action);
        exception
          when others => null;
        end;
        begin
          Guiyom.Actions.release (nested_action);
        exception
          when others => null;
        end;
        begin
          Guiyom.Actions.release (context_action);
        exception
          when others => null;
        end;
        begin
          Guiyom.Menus.destroy (submenu);
        exception
          when others => null;
        end;
        begin
          Guiyom.Menus.destroy (app.preview_menu);
        exception
          when others => null;
        end;
        begin
          Guiyom.Menus.destroy (app.ctx_menu);
        exception
          when others => null;
        end;
        app.menu_status_label := null;
        app.file_dialog_status_label := null;
        app.pages(Guiyom_Demo.Menus_Dialogs_Page) := null;
        Ada.Exceptions.reraise_occurrence (primary);
      end;
  end build_menus_dialogs_page;

  function semantic_size_name (size : Guiyom.Fonts.Semantic_Size)
  return String is
  begin
    case size is
      when Guiyom.Fonts.XX_Small => return "XX_Small";
      when Guiyom.Fonts.X_Small  => return "X_Small";
      when Guiyom.Fonts.Small    => return "Small";
      when Guiyom.Fonts.Medium   => return "Medium";
      when Guiyom.Fonts.Large    => return "Large";
      when Guiyom.Fonts.X_Large  => return "X_Large";
      when Guiyom.Fonts.XX_Large => return "XX_Large";
    end case;
  end semantic_size_name;

  function font_size_query (label : Guiyom.Widget.Label.Label_Access)
  return String
  is
    request : constant Guiyom.Fonts.Size_Request :=
      Guiyom.Widget.Label.get_font_size_request (label.all);
    resolved : constant Guiyom.Coord :=
      Guiyom.Widget.Label.get_resolved_font_size (label.all);
  begin
    case request.mode is
      when Guiyom.Fonts.Theme_Default =>
        return "Theme_Default ->" & resolved'image;
      when Guiyom.Fonts.Named =>
        return "Named " & semantic_size_name (request.name) &
          " ->" & resolved'image;
      when Guiyom.Fonts.Numeric =>
        return "Numeric" & request.size'image & " ->" & resolved'image;
    end case;
  end font_size_query;

  procedure refresh_theme_font_status
    (app : in out Guiyom_Demo.App_Context)
  is
    theme : constant Guiyom.Theme.Definition := app.theme_size_sample.get_theme;
    scales : constant Guiyom.Scale_Set := app.win.get_scales;
    text : Unbounded_String := to_unbounded_string
      ("Last query: logical sizes before text scale." & ASCII.LF &
       "Theme Medium:" & theme.typography.default_font.size'image &
       ASCII.LF & "Observed text scale:" &
       scales.text_scale_factor.numerator'image & " /" &
       scales.text_scale_factor.denominator'image & ASCII.LF &
       "Sample: " & font_size_query (app.theme_size_sample));
  begin
    for size in Guiyom.Fonts.Semantic_Size loop
      append
        (text, ASCII.LF & font_size_query (app.theme_size_samples(size)));
    end loop;
    app.theme_size_status.set_text (to_string (text));
  end refresh_theme_font_status;

  procedure on_theme_font_named
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);

    app : constant App_Conversions.Object_Pointer := to_app (user_data);
    size : Guiyom.Fonts.Semantic_Size := Guiyom.Fonts.Medium;
  begin
    if app = null or else app.theme_size_sample = null then
      return;
    end if;
    declare
      request : constant Guiyom.Fonts.Size_Request :=
        Guiyom.Widget.Label.get_font_size_request (app.theme_size_sample.all);
    begin
      if request.mode = Guiyom.Fonts.Named then
        size :=
          (if request.name = Guiyom.Fonts.Semantic_Size'last then
             Guiyom.Fonts.Semantic_Size'first
           else
             Guiyom.Fonts.Semantic_Size'succ (request.name));
      end if;
    end;
    Guiyom.Widget.Label.set_font_size (app.theme_size_sample.all, size);
    refresh_theme_font_status (app.all);
  end on_theme_font_named;

  procedure on_theme_font_numeric
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);

    app : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if app = null or else app.theme_size_sample = null then
      return;
    end if;
    Guiyom.Widget.Label.set_font_size (app.theme_size_sample.all, 20);
    refresh_theme_font_status (app.all);
  end on_theme_font_numeric;

  procedure on_theme_font_reset
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);

    app : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if app = null or else app.theme_size_sample = null then
      return;
    end if;
    Guiyom.Widget.Label.reset_font_size (app.theme_size_sample.all);
    refresh_theme_font_status (app.all);
  end on_theme_font_reset;

  procedure on_theme_font_baseline
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);

    app : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if app = null or else app.theme_size_sample = null then
      return;
    end if;
    declare
      theme : Guiyom.Theme.Definition := app.theme_size_sample.get_theme;
    begin
      theme.typography.default_font.size :=
        (if theme.typography.default_font.size = 14 then 20 else 14);
      app.win.set_theme (theme);
    end;
    refresh_theme_font_status (app.all);
  end on_theme_font_baseline;

  procedure on_theme_font_query
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);

    app : constant App_Conversions.Object_Pointer := to_app (user_data);
  begin
    if app /= null and then app.theme_size_sample /= null then
      refresh_theme_font_status (app.all);
    end if;
  end on_theme_font_query;

  procedure build_theme_page (app : in out Guiyom_Demo.App_Context)
  is
    shell : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    viewport : constant Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access :=
      Guiyom.Widget.Scroll_Viewport.create
        (horizontal => Guiyom.Widget.Scroll_Viewport.Constrained,
         vertical   => Guiyom.Widget.Scroll_Viewport.Scrollable);
    scroll_bar : constant Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access :=
      Guiyom.Widget.Scroll_Bar.create
        (Guiyom.Widget.Scroll_Bar.Vertical,
         viewport.get_vertical_scroll_context);
    page : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
    named_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Next name");
    numeric_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Numeric 20");
    reset_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Reset size");
    baseline_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Medium 14 / 20");
    query_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Query sizes");
    button_row : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    tooltip_row : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    toggle_row : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    radio_row : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    tooltip_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Tooltip Target");
    disabled_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Disabled Tooltip");
    field : constant Guiyom.Widget.Text_Field.Text_Field_Access :=
      Guiyom.Widget.Text_Field.create ("");
    combo : constant Guiyom.Widget.Combo_Box.Combo_Box_Access :=
      Guiyom.Widget.Combo_Box.create;
    check_on : constant Guiyom.Widget.Check_Box.Check_Box_Access :=
      Guiyom.Widget.Check_Box.create ("Checked");
    check_off : constant Guiyom.Widget.Check_Box.Check_Box_Access :=
      Guiyom.Widget.Check_Box.create ("Unchecked");
    switch_on : constant Guiyom.Widget.Switch.Switch_Access :=
      Guiyom.Widget.Switch.create ("On");
    switch_off : constant Guiyom.Widget.Switch.Switch_Access :=
      Guiyom.Widget.Switch.create ("Off");
    radio_a : constant Guiyom.Widget.Radio_Button.Radio_Button_Access :=
      Guiyom.Widget.Radio_Button.create
        ("Choice A", app.theme_radio_group'unchecked_access);
    radio_b : constant Guiyom.Widget.Radio_Button.Radio_Button_Access :=
      Guiyom.Widget.Radio_Button.create
        ("Choice B", app.theme_radio_group'unchecked_access);
    expander : constant Guiyom.Widget.Expander.Expander_Access :=
      Guiyom.Widget.Expander.create ("Theme Expander");
    expander_content : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
  begin
    page.set_spacing (PAGE_GAP);
    button_row.set_spacing (8);
    tooltip_row.set_spacing (8);
    toggle_row.set_spacing (10);
    radio_row.set_spacing (10);

    add_title (page, "Theme Review: Light / Dark and interaction states");
    add_title
      (page,
       "Use the sidebar theme button, then hover, press, focus, and select.");

    add_title (page, "Semantic font sizes");
    add_title
      (page, "Each named sample follows the Window Theme's Medium baseline.");
    for size in Guiyom.Fonts.Semantic_Size loop
      app.theme_size_samples(size) := Guiyom.Widget.Label.create
        (semantic_size_name (size) & ": Aa café 한글 العربية");
      Guiyom.Widget.Label.set_font_size
        (app.theme_size_samples(size).all, size);
      add (page, Guiyom.Widget.Widget_Access(app.theme_size_samples(size)));
    end loop;

    add_title
      (page, "Replace the sample's size; reset keeps its bold and underline.");
    app.theme_size_sample := Guiyom.Widget.Label.create
      ("Sample: Aa café 한글 العربية");
    Guiyom.Widget.Label.set_font_size
      (app.theme_size_sample.all, Guiyom.Fonts.Medium);
    app.theme_size_sample.set_font_weight (Guiyom.Fonts.Bold);
    app.theme_size_sample.set_underline (True);
    add (page, Guiyom.Widget.Widget_Access(app.theme_size_sample));
    add_title
      (page, "Next name cycles all seven; after Numeric or Reset, it uses " &
       "Medium. Numeric 20 stays 20 when the baseline changes.");

    named_button.set_click_handler (on_theme_font_named'access, app'address);
    numeric_button.set_click_handler
      (on_theme_font_numeric'access, app'address);
    reset_button.set_click_handler (on_theme_font_reset'access, app'address);
    baseline_button.set_click_handler
      (on_theme_font_baseline'access, app'address);
    query_button.set_click_handler (on_theme_font_query'access, app'address);
    add (page, Guiyom.Widget.Widget_Access(named_button));
    add (page, Guiyom.Widget.Widget_Access(numeric_button));
    add (page, Guiyom.Widget.Widget_Access(reset_button));
    add (page, Guiyom.Widget.Widget_Access(baseline_button));
    add (page, Guiyom.Widget.Widget_Access(query_button));

    app.theme_size_status := Guiyom.Widget.Label.create
      ("Press Query sizes to read stored requests and logical sizes. " &
       "Query again after the sidebar preset or desktop text scale changes.");
    add (page, Guiyom.Widget.Widget_Access(app.theme_size_status));

    add_title
      (page,
       "Tooltip QA: hover Tooltip Target or Disabled Tooltip; focus the field below.");

    tooltip_button.set_tooltip_text
      ("Tooltip uses the Window overlay path for pointer hover and keyboard focus.");
    disabled_button.set_tooltip_text
      ("Disabled controls can still expose explanatory Tooltip text.");
    field.set_tooltip_text
      ("Keyboard focus may present this Tooltip when no pointer Tooltip is active.");

    button_row.add_child
      (Guiyom.Widget.Widget_Access
         (Guiyom.Widget.Button.create ("Hover / Press")));
    button_row.add_child
      (Guiyom.Widget.Widget_Access
         (Guiyom.Widget.Button.create ("Second Button")));
    tooltip_row.add_child (Guiyom.Widget.Widget_Access(tooltip_button));
    disabled_button.set_enabled (False);
    tooltip_row.add_child (Guiyom.Widget.Widget_Access(disabled_button));

    field.set_placeholder_text ("Focus this Text Field");
    combo.add_item ("First option");
    combo.add_item ("Second option");
    combo.add_item ("Third option");
    check_on.set_checked (True);
    switch_on.set_checked (True);
    radio_a.set_checked (True);

    toggle_row.add_child (Guiyom.Widget.Widget_Access(check_off));
    toggle_row.add_child (Guiyom.Widget.Widget_Access(check_on));
    toggle_row.add_child (Guiyom.Widget.Widget_Access(switch_off));
    toggle_row.add_child (Guiyom.Widget.Widget_Access(switch_on));
    radio_row.add_child (Guiyom.Widget.Widget_Access(radio_a));
    radio_row.add_child (Guiyom.Widget.Widget_Access(radio_b));

    expander_content.set_spacing (4);
    expander_content.add_child
      (Guiyom.Widget.Widget_Access
         (Guiyom.Widget.Label.create ("Line 1: watch the content begin to reveal.")));
    expander_content.add_child
      (Guiyom.Widget.Widget_Access
         (Guiyom.Widget.Label.create ("Line 2: the reveal height should grow smoothly.")));
    expander_content.add_child
      (Guiyom.Widget.Widget_Access
         (Guiyom.Widget.Label.create ("Line 3: reverse the motion while it is running.")));
    expander_content.add_child
      (Guiyom.Widget.Widget_Access
         (Guiyom.Widget.Label.create ("Line 4: following content must not be overpainted.")));
    expander_content.add_child
      (Guiyom.Widget.Widget_Access
         (Guiyom.Widget.Label.create ("Line 5: collapse should finish without a jump.")));
    expander.set_content (Guiyom.Widget.Widget_Access(expander_content));

    add (page, Guiyom.Widget.Widget_Access(button_row));
    add (page, Guiyom.Widget.Widget_Access(tooltip_row));
    add_title (page, "Tooltip focus Text Field");
    add (page, Guiyom.Widget.Widget_Access(field));
    add (page, Guiyom.Widget.Widget_Access(combo));
    add (page, Guiyom.Widget.Widget_Access(toggle_row));
    add (page, Guiyom.Widget.Widget_Access(radio_row));
    add (page, Guiyom.Widget.Widget_Access(expander));

    viewport.add_child (Guiyom.Widget.Widget_Access(page));
    shell.set_spacing (4);
    shell.add_child (Guiyom.Widget.Widget_Access(viewport));
    shell.set_child_grow_weight (Guiyom.Widget.Widget_Access(viewport), 1);
    shell.add_child (Guiyom.Widget.Widget_Access(scroll_bar));
    app.pages(Guiyom_Demo.Theme_Page) :=
      Guiyom.Widget.Widget_Access(shell);
  end build_theme_page;

  procedure build_tab_view_page (app : in out Guiyom_Demo.App_Context)
  is
    page : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
    controls : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    first_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Select First");
    last_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Select Last");
    rename_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Rename Selected");
    tail_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Add / Detach Tail");
    view : constant Guiyom.Widget.Tab_View.Tab_View_Access :=
      Guiyom.Widget.Tab_View.create;
  begin
    page.set_spacing (PAGE_GAP);
    controls.set_spacing (6);

    app.tab_view := view;
    app.tab_status_label := Guiyom.Widget.Label.create ("");
    view.set_selection_changed_handler
      (on_tab_selection_changed'access, app'address);

    add_title (page, "Tab View: selection, focus, overflow, dynamic pages");
    add_title
      (page,
       "Click tabs or use Left/Right/Home/End while the tab strip has focus. " &
       "Wheel over the strip to inspect horizontal overflow.");

    for index in 1 .. 12 loop
      declare
        title : constant String := demo_tab_title (index);
      begin
        app.tab_view.add_page
          (title,
           create_tab_page (title, interactive => index in 1 .. 2));
      end;
    end loop;

    first_button.set_click_handler (on_tab_first'access, app'address);
    last_button.set_click_handler (on_tab_last'access, app'address);
    rename_button.set_click_handler (on_tab_rename'access, app'address);
    tail_button.set_click_handler (on_tab_toggle_tail'access, app'address);
    controls.add_child (Guiyom.Widget.Widget_Access(first_button));
    controls.add_child (Guiyom.Widget.Widget_Access(last_button));
    controls.add_child (Guiyom.Widget.Widget_Access(rename_button));
    controls.add_child (Guiyom.Widget.Widget_Access(tail_button));

    add (page, Guiyom.Widget.Widget_Access(app.tab_status_label));
    add (page, Guiyom.Widget.Widget_Access(controls));
    add (page, Guiyom.Widget.Widget_Access(app.tab_view));
    page.set_child_grow_weight (Guiyom.Widget.Widget_Access(app.tab_view), 1);
    refresh_tab_status (app);

    app.pages(Guiyom_Demo.Tab_View_Page) := Guiyom.Widget.Widget_Access(page);
  end build_tab_view_page;

  procedure build_framework_page (app : in out Guiyom_Demo.App_Context)
  is
    page : constant Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
    refresh_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Refresh Diagnostics");
    action_button : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Run Guiyom.Action");
    tray_row : constant Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    tray_show : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Show Tray");
    tray_update : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Update Tray");
    tray_hide : constant Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("Hide Tray");
  begin
    page.set_spacing (PAGE_GAP);
    tray_row.set_spacing (8);

    add_title (page, "Framework Diagnostics and non-Widget facilities");
    add_title
      (page,
       "Snapshots refresh on demand; there is no diagnostics polling.");

    app.framework_status_label := Guiyom.Widget.Label.create ("");
    app.action_status_label := Guiyom.Widget.Label.create
      ("Action executions: 0");
    app.snapshot_status_label := Guiyom.Widget.Label.create ("");
    app.tray_status_label := Guiyom.Widget.Label.create
      ("Systray has not been initialized yet.");

    refresh_button.set_click_handler
      (on_refresh_framework'access, app'address);

    app.demo_action := Guiyom.Actions.create
      ("Framework Demo Action", on_demo_action'access, app'address);
    action_button.set_click_handler
      (on_execute_demo_action'access, app'address);

    tray_show.set_click_handler (on_tray_show'access, app'address);
    tray_update.set_click_handler (on_tray_update'access, app'address);
    tray_hide.set_click_handler (on_tray_hide'access, app'address);
    tray_row.add_child (Guiyom.Widget.Widget_Access(tray_show));
    tray_row.add_child (Guiyom.Widget.Widget_Access(tray_update));
    tray_row.add_child (Guiyom.Widget.Widget_Access(tray_hide));

    add (page, Guiyom.Widget.Widget_Access(app.framework_status_label));
    add (page, Guiyom.Widget.Widget_Access(refresh_button));
    add_title (page, "Actions and Menu snapshots");
    add (page, Guiyom.Widget.Widget_Access(app.action_status_label));
    add (page, Guiyom.Widget.Widget_Access(action_button));
    add (page, Guiyom.Widget.Widget_Access(app.snapshot_status_label));
    add_title (page, "Optional Guiyom.Systray consumer");
    add (page, Guiyom.Widget.Widget_Access(app.tray_status_label));
    add (page, Guiyom.Widget.Widget_Access(tray_row));

    refresh_framework_status (app);
    initialize_systray (app);

    app.pages(Guiyom_Demo.Framework_Page) :=
      Guiyom.Widget.Widget_Access(page);
  end build_framework_page;

  procedure build_all (app : in out Guiyom_Demo.App_Context) is
    procedure attach_page (page : Guiyom_Demo.Page_Id) is
    begin
      if app.pages(page) = null then
        raise Program_Error with
          "Guiyom demo page builder left a coverage page null";
      end if;
      begin
        attach_new_child
          (Guiyom.Widget.Widget_Access(app.content), app.pages(page));
      exception
        when others =>
          -- build_window is aborting, so no later callback may consume this
          -- page alias. The Window-owned content tree retains it if attachment
          -- committed before a later failure.
          app.pages(page) := null;
          raise;
      end;
    end attach_page;
  begin
    build_overview_page (app);
    attach_page (Guiyom_Demo.Overview_Page);
    build_basics_page (app);
    attach_page (Guiyom_Demo.Basics_Page);
    build_text_editor_page (app);
    attach_page (Guiyom_Demo.Text_Editor_Page);
    build_selection_page (app);
    attach_page (Guiyom_Demo.Selection_Page);
    build_progress_scroll_page (app);
    attach_page (Guiyom_Demo.Progress_Scroll_Page);
    build_list_page (app);
    attach_page (Guiyom_Demo.List_Page);
    build_images_page (app);
    attach_page (Guiyom_Demo.Images_Page);
    build_layouts_page (app);
    attach_page (Guiyom_Demo.Layouts_Page);
    build_menus_dialogs_page (app);
    attach_page (Guiyom_Demo.Menus_Dialogs_Page);
    build_theme_page (app);
    attach_page (Guiyom_Demo.Theme_Page);
    build_tab_view_page (app);
    attach_page (Guiyom_Demo.Tab_View_Page);
    build_framework_page (app);
    attach_page (Guiyom_Demo.Framework_Page);

    app.content.set_visible_child (app.pages(Guiyom_Demo.Overview_Page));
  end build_all;

end Guiyom_Demo_Pages;

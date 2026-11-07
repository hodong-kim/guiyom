-- ============================================================================
-- guiyom_demo.adb
-- Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Clair.Status;
with Guiyom.Text_Layout;
with Guiyom.Events;
with Guiyom.Theme.Guiyom;
with Guiyom.Widget.About_Dialog;
with Guiyom.Widget.Button;
with Guiyom.Widget.Check_Box;
with Guiyom.Widget.Combo_Box;
with Guiyom.Widget.Layout.Form;
with Guiyom.Widget.Layout.Flow;
with Guiyom.Widget.Layout.Grid;
with Guiyom.Widget.List_View;
with Guiyom.Widget.Switch;
with Guiyom.Widget.Text_Field;
with Guiyom.Widget.Expander;
with Guiyom.Widget.Scroll_Area;
with Guiyom.Widget.Scroll_Bar;
with Guiyom_Demo_Pages;
with Guiyom_Demo_Native_Path;
with System;
with System.Address_To_Access_Conversions;

package body Guiyom_Demo is

  use type Clair.Status.Code;
  use type Guiyom.Widget.Widget_Access;

  -- Adopt one newly-created detached Widget into its intended parent.  If the
  -- structural transfer fails before attachment, reclaim the still-detached
  -- object without replacing the primary construction failure.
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
            -- Ownership is ambiguous.  Do not risk a double destroy.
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

  procedure attach_new_window_child
    (window : in out Guiyom.Widget.Window.Handle;
     child  : not null Guiyom.Widget.Widget_Access)
  is
  begin
    window.add_child (child);
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
        owned   : Guiyom.Widget.Widget_Access := child;
      begin
        Ada.Exceptions.save_occurrence (primary, failure);
        begin
          if child.get_parent /= null then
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
  end attach_new_window_child;

  protected body Manual_Dialog_Activity is
    function available return Boolean is
    begin
      return not shutting_down and then active.is_null and then
        callbacks_in_flight = 0;
    end available;

    procedure set_active
      (value    : Guiyom.Widget.Window.Handle;
       accepted : out Boolean)
    is
    begin
      accepted := not shutting_down and then active.is_null and then
        callbacks_in_flight = 0 and then not value.is_null;
      if accepted then
        active := value;
      end if;
    end set_active;

    procedure begin_completion (update_ui : out Boolean) is
    begin
      active := Guiyom.Widget.Window.NULL_HANDLE;
      update_ui := not shutting_down;
      if update_ui then
        if callbacks_in_flight = Natural'Last then
          raise Program_Error with
            "Guiyom demo File Dialog callback count exhausted";
        end if;
        callbacks_in_flight := callbacks_in_flight + 1;
      end if;
    end begin_completion;

    procedure end_completion is
    begin
      if callbacks_in_flight = 0 then
        raise Program_Error with
          "Guiyom demo File Dialog callback accounting underflow";
      end if;
      callbacks_in_flight := callbacks_in_flight - 1;
    end end_completion;

    procedure begin_shutdown (value : out Guiyom.Widget.Window.Handle) is
    begin
      shutting_down := True;
      value := active;
      active := Guiyom.Widget.Window.NULL_HANDLE;
    end begin_shutdown;

    entry wait_for_callbacks when callbacks_in_flight = 0 is
    begin
      null;
    end wait_for_callbacks;
  end Manual_Dialog_Activity;

  DEMO_SIZE_LIMITS : constant
    Guiyom.Client_Size_Limits :=
      (horizontal =>
         (minimum => 640,
          maximum =>
            (kind => Guiyom.Unbounded_Client_Maximum)),
       vertical =>
         (minimum => 480,
          maximum =>
            (kind => Guiyom.Unbounded_Client_Maximum)));

  SIDEBAR_SIZE_POLICY : constant Guiyom.Size_Policy :=
    (horizontal =>
       (minimum   => (kind => Guiyom.Finite_Extent, value => 224),
        preferred => (kind => Guiyom.Finite_Extent, value => 240),
        maximum   => (kind => Guiyom.Unspecified_Maximum)),
     vertical =>
       (minimum   => (kind => Guiyom.Unspecified_Extent),
        preferred => (kind => Guiyom.Unspecified_Extent),
        maximum   => (kind => Guiyom.Unspecified_Maximum)));

  type Page_Token is record
    page : Page_Id := Overview_Page;
  end record;

  type Page_Token_Array is array (Page_Id) of aliased Page_Token;

  PAGE_TOKENS : constant Page_Token_Array :=
    [Overview_Page      => (page => Overview_Page),
     Basics_Page        => (page => Basics_Page),
     Text_Editor_Page   => (page => Text_Editor_Page),
     Selection_Page     => (page => Selection_Page),
     Progress_Scroll_Page => (page => Progress_Scroll_Page),
     List_Page          => (page => List_Page),
     Images_Page        => (page => Images_Page),
     Layouts_Page       => (page => Layouts_Page),
     Menus_Dialogs_Page => (page => Menus_Dialogs_Page),
     Theme_Page         => (page => Theme_Page),
     Tab_View_Page      => (page => Tab_View_Page),
     Framework_Page     => (page => Framework_Page)];

  package Page_Token_Conversions is new System.Address_To_Access_Conversions
    (Page_Token);
  use type Page_Token_Conversions.Object_Pointer;

  overriding procedure retain (self : in out Demo_Adapter) is
  begin
    null;
  end retain;

  overriding procedure release (self : in out Demo_Adapter) is
  begin
    null;
  end release;

  overriding function get_item_count (self : Demo_Adapter) return Natural
  is
    pragma Unreferenced (self);
  begin
    return 10_000;
  end get_item_count;

  overriding function create_widget (self : Demo_Adapter)
  return Guiyom.Widget.Widget_Access
  is
    pragma Unreferenced (self);

    label : constant Guiyom.Widget.Label.Label_Access :=
      Guiyom.Widget.Label.create ("", wrap => Guiyom.Text_Layout.None);
  begin
    return Guiyom.Widget.Widget_Access(label);
  end create_widget;

  overriding procedure bind_widget
    (self   : Demo_Adapter;
     widget : Guiyom.Widget.Widget_Access;
     index  : Positive)
  is
    pragma Unreferenced (self);

    label : constant Guiyom.Widget.Label.Label_Access :=
      Guiyom.Widget.Label.Label_Access(widget);
  begin
    label.set_text ("Virtual Item #" & Positive'image (index));
  end bind_widget;

  procedure on_nav_click
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);

    token : constant Page_Token_Conversions.Object_Pointer :=
      Page_Token_Conversions.to_pointer (user_data);
  begin
    if token = null or else app.pages(token.page) = null then
      return;
    end if;
    app.content.set_visible_child (app.pages(token.page));
  end on_nav_click;

  procedure on_theme_toggle_click
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender, user_data);
  begin
    app.current_theme_is_dark := not app.current_theme_is_dark;
    if app.current_theme_is_dark then
      app.win.set_theme (Guiyom.Theme.Guiyom.dark);
    else
      app.win.set_theme (Guiyom.Theme.Guiyom.light);
    end if;
  end on_theme_toggle_click;

  procedure on_action_exit (user_data : System.Address)
  is
    pragma Unreferenced (user_data);

    status : constant Clair.Status.Code :=
      Clair.Event_Loop.quit (app.main_loop);
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with "Guiyom demo quit failed";
    end if;
  end on_action_exit;

  procedure on_action_about (user_data : System.Address)
  is
    pragma Unreferenced (user_data);

    about : Guiyom.Widget.Window.Handle;
  begin
    about := Guiyom.Widget.About_Dialog.create
      (context => app.win.get_session,
       transient_for => app.win,
       application_name => "Guiyom",
       logo_path        => Guiyom_Demo_Native_Path.asset_file_name
         (app.asset_directory, "guiyom-logo.svg"),
       version          => "Feature Gallery",
       description      => "Widget toolkit feature gallery",
       license_text     => DEMO_LICENSE_NOTICE,
       website_text     => "Nimfsoft",
       website_uri      => "https://nimfsoft.com");
    pragma Unreferenced (about);
  end on_action_about;

  function on_window_close
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma Unreferenced (sender, ev, user_data);

    status : Clair.Status.Code;
  begin
    app.close_requested := True;
    status := Clair.Event_Loop.quit (app.main_loop);
    if status /= Clair.Status.OK then
      raise Program_Error with "Guiyom demo quit failed";
    end if;
    return True;
  end on_window_close;

  procedure build_menus
  is
    file_menu    : Guiyom.Menus.Menu_Model_Access := null;
    edit_menu    : Guiyom.Menus.Menu_Model_Access := null;
    help_menu    : Guiyom.Menus.Menu_Model_Access := null;
    exit_action  : Guiyom.Actions.Action_Access := null;
    about_action : Guiyom.Actions.Action_Access := null;

    procedure append_owned_item
      (model  : not null Guiyom.Menus.Menu_Model_Access;
       label  : String;
       action : in out Guiyom.Actions.Action_Access)
    is
    begin
      Guiyom.Menus.append_item (model.all, label, action);
      action := null;
    end append_owned_item;

    procedure append_owned_submenu
      (model   : not null Guiyom.Menus.Menu_Model_Access;
       label   : String;
       submenu : in out Guiyom.Menus.Menu_Model_Access)
    is
    begin
      Guiyom.Menus.append_submenu (model.all, label, submenu);
      submenu := null;
    end append_owned_submenu;

    procedure cleanup_local_owners is
    begin
      begin
        Guiyom.Actions.release (exit_action);
      exception
        when others => null;
      end;
      begin
        Guiyom.Actions.release (about_action);
      exception
        when others => null;
      end;
      begin
        Guiyom.Menus.destroy (file_menu);
      exception
        when others => null;
      end;
      begin
        Guiyom.Menus.destroy (edit_menu);
      exception
        when others => null;
      end;
      begin
        Guiyom.Menus.destroy (help_menu);
      exception
        when others => null;
      end;
    end cleanup_local_owners;
  begin
    file_menu := Guiyom.Menus.create;
    edit_menu := Guiyom.Menus.create;
    help_menu := Guiyom.Menus.create;
    exit_action := Guiyom.Actions.create ("Exit", on_action_exit'access);
    about_action :=
      Guiyom.Actions.create ("About Guiyom", on_action_about'access);
    app.top_model := Guiyom.Menus.create;

    Guiyom.Menus.append_item (file_menu.all, "New", null);
    Guiyom.Menus.append_item (file_menu.all, "Open", null);
    Guiyom.Menus.append_separator (file_menu.all);
    append_owned_item (file_menu, "Exit", exit_action);

    Guiyom.Menus.append_item (edit_menu.all, "Undo", null);
    Guiyom.Menus.append_item (edit_menu.all, "Redo", null);
    Guiyom.Menus.append_separator (edit_menu.all);
    Guiyom.Menus.append_item (edit_menu.all, "Cut", null);
    Guiyom.Menus.append_item (edit_menu.all, "Copy", null);
    Guiyom.Menus.append_item (edit_menu.all, "Paste", null);

    append_owned_item (help_menu, "About Guiyom...", about_action);

    append_owned_submenu (app.top_model, "File", file_menu);
    append_owned_submenu (app.top_model, "Edit", edit_menu);
    append_owned_submenu (app.top_model, "Help", help_menu);

    app.menu_bar := Guiyom.Widget.Menu_Bar.create (app.top_model);
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.save_occurrence (primary, failure);
        cleanup_local_owners;
        if Guiyom.Widget.Widget_Access(app.menu_bar) /= null then
          declare
            widget : Guiyom.Widget.Widget_Access :=
              Guiyom.Widget.Widget_Access(app.menu_bar);
          begin
            begin
              Guiyom.Widget.destroy (widget);
            exception
              when others => null;
            end;
            app.menu_bar := null;
          end;
        end if;
        begin
          Guiyom.Menus.destroy (app.top_model);
        exception
          when others => null;
        end;
        Ada.Exceptions.reraise_occurrence (primary);
      end;
  end build_menus;

  procedure build_sidebar is
    procedure add_item
      (parent : Guiyom.Widget.Layout.Column.Column_Access;
       text   : String;
       page   : Page_Id)
    is
      button : constant Guiyom.Widget.Button.Button_Access :=
        Guiyom.Widget.Button.create (text);
    begin
      attach_new_child
        (Guiyom.Widget.Widget_Access(parent),
         Guiyom.Widget.Widget_Access(button));
      button.set_click_handler
        (on_nav_click'access, PAGE_TOKENS(page)'address);
    end add_item;

    function create_group
      (title : String) return Guiyom.Widget.Layout.Column.Column_Access
    is
      section : constant Guiyom.Widget.Expander.Expander_Access :=
        Guiyom.Widget.Expander.create (title);
      content : Guiyom.Widget.Layout.Column.Column_Access := null;
    begin
      attach_new_child
        (Guiyom.Widget.Widget_Access(app.sidebar),
         Guiyom.Widget.Widget_Access(section));

      content := Guiyom.Widget.Layout.Column.create;
      begin
        section.set_content (Guiyom.Widget.Widget_Access(content));
      exception
        when failure : others =>
          declare
            primary : Ada.Exceptions.Exception_Occurrence;
            widget  : Guiyom.Widget.Widget_Access :=
              Guiyom.Widget.Widget_Access(content);
          begin
            Ada.Exceptions.save_occurrence (primary, failure);
            begin
              if content.get_parent =
                 Guiyom.Widget.Widget_Access(section)
              then
                widget := null;
              end if;
            exception
              when others =>
                widget := null;
            end;
            if widget /= null then
              begin
                Guiyom.Widget.destroy (widget);
              exception
                when others => null;
              end;
            end if;
            Ada.Exceptions.reraise_occurrence (primary);
          end;
      end;

      content.set_spacing (4);
      section.set_expanded (True);
      return content;
    end create_group;

    group : Guiyom.Widget.Layout.Column.Column_Access := null;
  begin
    group := create_group ("Basic Widgets");
    add_item (group, "Overview", Overview_Page);
    add_item (group, "Label", Basics_Page);
    add_item (group, "Button", Basics_Page);
    add_item (group, "Hyperlink", Basics_Page);
    add_item (group, "Text Field", Basics_Page);
    add_item (group, "Text Editor", Text_Editor_Page);

    group := create_group ("Selection & Input");
    add_item (group, "Check Box", Selection_Page);
    add_item (group, "Radio Button", Selection_Page);
    add_item (group, "Switch", Selection_Page);
    add_item (group, "Combo Box", Selection_Page);
    add_item (group, "Expander", Selection_Page);

    group := create_group ("Display & Data");
    add_item (group, "Progress Bar", Progress_Scroll_Page);
    add_item (group, "Scroll Bar", Progress_Scroll_Page);
    add_item (group, "Scroll Viewport", Progress_Scroll_Page);
    add_item (group, "List View", List_Page);
    add_item (group, "Image", Images_Page);
    add_item (group, "Image Button", Images_Page);

    group := create_group ("Layouts & Containers");
    add_item (group, "Row", Layouts_Page);
    add_item (group, "Column", Layouts_Page);
    add_item (group, "Grid", Layouts_Page);
    add_item (group, "Flow", Images_Page);
    add_item (group, "Stack", Layouts_Page);
    add_item (group, "Frame", Layouts_Page);
    add_item (group, "Split Pane", Layouts_Page);
    add_item (group, "Tab View", Tab_View_Page);

    group := create_group ("Menus & Windows");
    add_item (group, "Window", Overview_Page);
    add_item (group, "Menu Bar", Menus_Dialogs_Page);
    add_item (group, "Context Menu", Menus_Dialogs_Page);
    add_item (group, "About Dialog", Menus_Dialogs_Page);
    add_item (group, "File Dialog", Menus_Dialogs_Page);
    add_item (group, "Tooltip", Theme_Page);

    group := create_group ("Demo Tools");
    add_item (group, "Theme Review", Theme_Page);
    add_item (group, "Framework", Framework_Page);

    declare
      theme_button : constant Guiyom.Widget.Button.Button_Access :=
        Guiyom.Widget.Button.create ("Toggle Light / Dark");
    begin
      attach_new_child
        (Guiyom.Widget.Widget_Access(app.sidebar),
         Guiyom.Widget.Widget_Access(theme_button));
      theme_button.set_click_handler (on_theme_toggle_click'access);
    end;
  end build_sidebar;

  procedure build_window is
    sidebar_shell : Guiyom.Widget.Layout.Row.Row_Access := null;
    sidebar_view  : Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access := null;
    sidebar_bar   : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access := null;
  begin
    app.win := Guiyom.Widget.Window.create
                 (context             => app.session'unchecked_access,
                  initial_client_size =>
                    (width  => Guiyom.Extent(800),
                     height => Guiyom.Extent(600)),
                  title               => "Guiyom Feature Gallery");
    declare
      limits_supported : constant Boolean :=
        app.win.set_size_limits (DEMO_SIZE_LIMITS);
      pragma unreferenced (limits_supported);
    begin
      null;
    end;

    app.win.add_listener
      (Guiyom.Events.Window_Close, on_window_close'access);

    -- Publish one Window-owned construction root immediately.  Every later
    -- Widget subtree is transferred under this root before the next independent
    -- construction phase can fail.
    app.main_layout := Guiyom.Widget.Layout.Column.create;
    app.main_layout.set_spacing (0);
    attach_new_window_child
      (app.win, Guiyom.Widget.Widget_Access(app.main_layout));

    build_menus;
    attach_new_child
      (Guiyom.Widget.Widget_Access(app.main_layout),
       Guiyom.Widget.Widget_Access(app.menu_bar));

    app.main_area := Guiyom.Widget.Layout.Row.create;
    app.main_area.set_spacing (16);
    app.main_area.set_padding
      ((left => 16, top => 16, right => 16, bottom => 16));
    attach_new_child
      (Guiyom.Widget.Widget_Access(app.main_layout),
       Guiyom.Widget.Widget_Access(app.main_area));
    app.main_layout.set_child_grow_weight
      (Guiyom.Widget.Widget_Access(app.main_area), 1);

    sidebar_shell := Guiyom.Widget.Layout.Row.create;
    sidebar_shell.set_spacing (4);
    sidebar_shell.set_size_policy (SIDEBAR_SIZE_POLICY);
    attach_new_child
      (Guiyom.Widget.Widget_Access(app.main_area),
       Guiyom.Widget.Widget_Access(sidebar_shell));

    sidebar_view := Guiyom.Widget.Scroll_Viewport.create
      (horizontal => Guiyom.Widget.Scroll_Viewport.Constrained,
       vertical   => Guiyom.Widget.Scroll_Viewport.Scrollable);
    attach_new_child
      (Guiyom.Widget.Widget_Access(sidebar_shell),
       Guiyom.Widget.Widget_Access(sidebar_view));
    sidebar_shell.set_child_grow_weight
      (Guiyom.Widget.Widget_Access(sidebar_view), 1);

    app.sidebar := Guiyom.Widget.Layout.Column.create;
    app.sidebar.set_spacing (6);
    attach_new_child
      (Guiyom.Widget.Widget_Access(sidebar_view),
       Guiyom.Widget.Widget_Access(app.sidebar));

    sidebar_bar := Guiyom.Widget.Scroll_Bar.create
      (Guiyom.Widget.Scroll_Bar.Vertical,
       sidebar_view.get_vertical_scroll_context);
    attach_new_child
      (Guiyom.Widget.Widget_Access(sidebar_shell),
       Guiyom.Widget.Widget_Access(sidebar_bar));

    app.content := Guiyom.Widget.Layout.Stack.create;
    attach_new_child
      (Guiyom.Widget.Widget_Access(app.main_area),
       Guiyom.Widget.Widget_Access(app.content));
    app.main_area.set_child_grow_weight
      (Guiyom.Widget.Widget_Access(app.content), 4);

    Guiyom_Demo_Pages.build_all (app);
    build_sidebar;

    app.win.set_visible (True);
  end build_window;

  procedure on_reference_apply
    (sender : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address) is
    pragma Unreferenced (sender, user_data);
  begin
    app.basic_status_label.set_text ("Apply clicked");
  end on_reference_apply;

  procedure on_reference_cancel
    (sender : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address) is
    pragma Unreferenced (sender, user_data);
  begin
    app.basic_status_label.set_text ("Cancel clicked");
  end on_reference_cancel;

  -- Focus listeners run off LCBS with sender storage retained by dispatch.
  -- This is only the fixed reference settings subtree, not ancestor auto-scrolling.
  function on_reference_settings_focus
    (sender : access Guiyom.Widget.Object'class;
     ev : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma Unreferenced (ev, user_data);
    current, next_parent : aliased Guiyom.Widget.Widget_Access := null;

    procedure release_once
      (receipt : not null access Guiyom.Widget.Widget_Access) is
      owned : constant Guiyom.Widget.Widget_Access := receipt.all;
    begin
      -- Relinquish local retry authority before release; failure is ambiguous.
      receipt.all := null;
      if owned /= null then
        Guiyom.Widget.release_live (owned);
      end if;
    end release_once;
  begin
    current := sender.get_parent_retained;
    -- Longest registered chain: Diagnostics -> content -> Expander -> group
    -- -> Viewport -> Area (five edges). Form/Row value controls need four.
    -- Reveal the first live Area in that bounded current ancestry, subject to
    -- its membership/focus checks. A missing or longer chain is not revealed.
    for depth in 1 .. 5 loop
      if current = null then
        return False;
      end if;
      if current.all in Guiyom.Widget.Scroll_Area.Object'class then
        declare
          accepted : constant Boolean :=
            Guiyom.Widget.Scroll_Area.Scroll_Area_Access(current).ensure_visible
              (Guiyom.Widget.Widget_Access(sender), only_if_focused => True);
          pragma Unreferenced (accepted);
        begin
          null;
        end;
        release_once (current'access);
        return False;
      end if;
      if depth < 5 then
        next_parent := current.get_parent_retained;
      end if;
      release_once (current'access);
      current := next_parent;
      next_parent := null;
    end loop;
    return False;
  exception
    when failure : others =>
      begin
        release_once (next_parent'access);
      exception
        when others => null;
      end;
      begin
        release_once (current'access);
      exception
        when others => null;
      end;
      Ada.Exceptions.reraise_occurrence (failure);
  end on_reference_settings_focus;

  procedure build_reference
    (mode : Reference_Basic_Mode; dense : Boolean) is
    group : Guiyom.Widget.Layout.Column.Column_Access;
    settings_parent : Guiyom.Widget.Widget_Access;
    radio_group : Guiyom.Widget.Widget_Access;
    actions : Guiyom.Widget.Layout.Row.Row_Access;
    value_group : Guiyom.Widget.Widget_Access;
    form : Guiyom.Widget.Layout.Form.Form_Access;
    dense_grid : Guiyom.Widget.Layout.Grid.Grid_Access;
    settings_area : Guiyom.Widget.Scroll_Area.Scroll_Area_Access;
    radio : Guiyom.Widget.Radio_Button.Radio_Button_Access;
    combo : Guiyom.Widget.Combo_Box.Combo_Box_Access;
    expander : Guiyom.Widget.Expander.Expander_Access;
    content : Guiyom.Widget.Layout.Column.Column_Access;
    button : Guiyom.Widget.Button.Button_Access;

    -- Fresh detached child only. On failure, never infer ownership from the
    -- return path: specialized attachment operations can commit first.
    procedure settle_unattached (child : Guiyom.Widget.Widget_Access) is
      owned : Guiyom.Widget.Widget_Access := child;
    begin
      begin
        if child.get_parent /= null then
          owned := null;
        end if;
      exception
        when others => owned := null;
      end;
      if owned /= null then
        begin
          Guiyom.Widget.destroy (owned);
        exception
          when others => null;
        end;
      end if;
    end settle_unattached;

    procedure register_settings_focus (child : Guiyom.Widget.Widget_Access) is
    begin
      child.add_listener
        (Guiyom.Events.Focus_In, on_reference_settings_focus'access);
    end register_settings_focus;

    procedure attach_settings_control
      (parent : not null Guiyom.Widget.Widget_Access;
       child : not null Guiyom.Widget.Widget_Access) is
    begin
      attach_new_child (parent, child);
      register_settings_focus (child);
    end attach_settings_control;

    procedure attach_cell
      (child : Guiyom.Widget.Widget_Access;
       row : Positive;
       role : Guiyom.Widget.Layout.Form.Cell_Role) is
      use type Guiyom.Widget.Layout.Form.Cell_Role;
    begin
      form.add_cell (child, row, role);
      if role = Guiyom.Widget.Layout.Form.Value_Cell then
        register_settings_focus (child);
      end if;
    exception
      when failure : others =>
        settle_unattached (child);
        Ada.Exceptions.reraise_occurrence (failure);
    end attach_cell;

    procedure attach_dense_cell
      (child : Guiyom.Widget.Widget_Access; column : Positive) is
    begin
      dense_grid.add_cell (child, row => 1, column => column);
    exception
      when failure : others =>
        settle_unattached (child);
        Ada.Exceptions.reraise_occurrence (failure);
    end attach_dense_cell;
  begin
    app.win := Guiyom.Widget.Window.create
      (context => app.session'unchecked_access,
       initial_client_size => (width => 800, height => 600),
       title => (if dense then "Guiyom DENSE reference - "
                 else "Guiyom BASIC reference - ") &
         (if mode = Raw_Basic then "raw" else "idiomatic"));
    declare
      limits_supported : constant Boolean :=
        app.win.set_size_limits (DEMO_SIZE_LIMITS);
      pragma Unreferenced (limits_supported);
    begin
      null;
    end;
    app.win.add_listener (Guiyom.Events.Window_Close, on_window_close'access);
    app.main_layout := Guiyom.Widget.Layout.Column.create;
    attach_new_window_child
      (app.win, Guiyom.Widget.Widget_Access(app.main_layout));
    attach_new_child
      (Guiyom.Widget.Widget_Access(app.main_layout),
       Guiyom.Widget.Widget_Access
         (Guiyom.Widget.Label.create ("General settings")));
    attach_new_child
      (Guiyom.Widget.Widget_Access(app.main_layout),
       Guiyom.Widget.Widget_Access
         (Guiyom.Widget.Label.create ("Configure the options below.")));
    settings_parent := Guiyom.Widget.Widget_Access(app.main_layout);
    if dense then
      dense_grid := Guiyom.Widget.Layout.Grid.create;
      attach_new_child (settings_parent,
        Guiyom.Widget.Widget_Access(dense_grid));
      if mode = Idiomatic_Basic then
        dense_grid.set_spacing (16);
      end if;
    end if;
    -- Both reference forms preserve their finite settings width while exposing
    -- vertical overflow. BASIC also exceeds its client height at enlarged text.
    -- The root labels/action row and DENSE sibling List/Tabs remain outside.
    settings_area := Guiyom.Widget.Scroll_Area.create
      (horizontal_policy => Guiyom.Widget.Scroll_Area.Never,
       vertical_policy => Guiyom.Widget.Scroll_Area.Automatic,
       horizontal_axis => Guiyom.Widget.Scroll_Viewport.Constrained,
       vertical_axis => Guiyom.Widget.Scroll_Viewport.Scrollable);
    if dense then
      attach_dense_cell (Guiyom.Widget.Widget_Access(settings_area), 1);
    else
      attach_new_child (settings_parent, Guiyom.Widget.Widget_Access(settings_area));
    end if;
    group := Guiyom.Widget.Layout.Column.create;
    begin
      settings_area.set_content (Guiyom.Widget.Widget_Access(group));
    exception
      when failure : others =>
        settle_unattached (Guiyom.Widget.Widget_Access(group));
        Ada.Exceptions.reraise_occurrence (failure);
    end;
    attach_settings_control (Guiyom.Widget.Widget_Access(group),
      Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Check_Box.create ("Enable option")));
    -- DENSE columns may be narrower than the two radio labels together.
    -- Wrap complete controls instead of compressing a fixed horizontal row.
    radio_group :=
      (if dense then Guiyom.Widget.Widget_Access
         (Guiyom.Widget.Layout.Flow.create)
       else Guiyom.Widget.Widget_Access
         (Guiyom.Widget.Layout.Row.create));
    attach_new_child (Guiyom.Widget.Widget_Access(group),
      radio_group);
    radio := Guiyom.Widget.Radio_Button.create
      ("Balanced", app.selection_radio_group'unchecked_access);
    attach_settings_control (radio_group,
      Guiyom.Widget.Widget_Access(radio));
    radio.set_checked (True);
    attach_settings_control (radio_group,
      Guiyom.Widget.Widget_Access(Guiyom.Widget.Radio_Button.create
        ("Efficiency", app.selection_radio_group'unchecked_access)));
    attach_settings_control (Guiyom.Widget.Widget_Access(group),
      Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Switch.create ("Apply immediately")));

    if mode = Idiomatic_Basic then
      form := Guiyom.Widget.Layout.Form.create;
      attach_new_child (Guiyom.Widget.Widget_Access(group),
        Guiyom.Widget.Widget_Access(form));
      attach_cell (Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Label.create ("Name")), 1,
        Guiyom.Widget.Layout.Form.Label_Cell);
      attach_cell (Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Text_Field.create ("Example")), 1,
        Guiyom.Widget.Layout.Form.Value_Cell);
      attach_cell (Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Label.create ("Synchronization mode")), 2,
        Guiyom.Widget.Layout.Form.Label_Cell);
      combo := Guiyom.Widget.Combo_Box.create;
      attach_cell (Guiyom.Widget.Widget_Access(combo), 2,
        Guiyom.Widget.Layout.Form.Value_Cell);
      form.set_spacing (8);
    else
      -- Raw DENSE pairs use ordinary default Columns so each full label and
      -- value shares the constrained width; vertical overflow stays scrollable.
      -- BASIC retains its ordinary Rows. No control sizing/style is overridden.
      value_group :=
        (if dense then Guiyom.Widget.Widget_Access
           (Guiyom.Widget.Layout.Column.create)
         else Guiyom.Widget.Widget_Access(Guiyom.Widget.Layout.Row.create));
      attach_new_child (Guiyom.Widget.Widget_Access(group),
        value_group);
      attach_new_child (value_group,
        Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create ("Name")));
      attach_settings_control (value_group,
        Guiyom.Widget.Widget_Access(Guiyom.Widget.Text_Field.create ("Example")));
      value_group :=
        (if dense then Guiyom.Widget.Widget_Access
           (Guiyom.Widget.Layout.Column.create)
         else Guiyom.Widget.Widget_Access(Guiyom.Widget.Layout.Row.create));
      attach_new_child (Guiyom.Widget.Widget_Access(group),
        value_group);
      attach_new_child (value_group,
        Guiyom.Widget.Widget_Access
          (Guiyom.Widget.Label.create ("Synchronization mode")));
      combo := Guiyom.Widget.Combo_Box.create;
      attach_settings_control (value_group,
        Guiyom.Widget.Widget_Access(combo));
    end if;
    combo.add_item ("Automatic");
    combo.add_item ("Manual");
    combo.add_item ("Disabled");

    expander := Guiyom.Widget.Expander.create ("More settings");
    attach_settings_control (Guiyom.Widget.Widget_Access(group),
      Guiyom.Widget.Widget_Access(expander));
    content := Guiyom.Widget.Layout.Column.create;
    begin
      expander.set_content (Guiyom.Widget.Widget_Access(content));
    exception
      when failure : others =>
        settle_unattached (Guiyom.Widget.Widget_Access(content));
        Ada.Exceptions.reraise_occurrence (failure);
    end;
    attach_new_child (Guiyom.Widget.Widget_Access(content),
      Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Label.create ("Additional options")));
    attach_settings_control (Guiyom.Widget.Widget_Access(content),
      Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Check_Box.create ("Enable diagnostics")));

    if dense then
      declare
        dense_column : constant Guiyom.Widget.Layout.Column.Column_Access :=
          Guiyom.Widget.Layout.Column.create;
        list_row : Guiyom.Widget.Layout.Row.Row_Access;
        list : Guiyom.Widget.List_View.List_View_Access;
        scroll_bar : Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access;
        tabs : Guiyom.Widget.Tab_View.Tab_View_Access;
      begin
        attach_dense_cell (Guiyom.Widget.Widget_Access(dense_column), 2);
        if mode = Idiomatic_Basic then
          dense_column.set_spacing (16);
        end if;
        -- Both DENSE forms use two equal default-weight Grid columns.
        -- Keep automatic, font-responsive List row height within each cell.
        list_row := Guiyom.Widget.Layout.Row.create;
        attach_new_child (Guiyom.Widget.Widget_Access(dense_column),
          Guiyom.Widget.Widget_Access(list_row));
        list := Guiyom.Widget.List_View.create (app.adapter'unchecked_access);
        attach_new_child (Guiyom.Widget.Widget_Access(list_row),
          Guiyom.Widget.Widget_Access(list));
        scroll_bar := Guiyom.Widget.Scroll_Bar.create
          (Guiyom.Widget.Scroll_Bar.Vertical, list.get_vertical_scroll_context);
        attach_new_child (Guiyom.Widget.Widget_Access(list_row),
          Guiyom.Widget.Widget_Access(scroll_bar));
        tabs := Guiyom.Widget.Tab_View.create;
        attach_new_child (Guiyom.Widget.Widget_Access(dense_column),
          Guiyom.Widget.Widget_Access(tabs));
        for index in 1 .. 2 loop
          declare
            title : constant String :=
              (if index = 1 then "Details" else "Notes");
            tab_page : constant Guiyom.Widget.Layout.Column.Column_Access :=
              Guiyom.Widget.Layout.Column.create;
          begin
            -- add_page can attach before a later refresh raises. Reconcile
            -- ownership before reclaiming, as for the BASIC Expander content.
            begin
              tabs.add_page (title, Guiyom.Widget.Widget_Access(tab_page));
            exception
              when failure : others =>
                settle_unattached (Guiyom.Widget.Widget_Access(tab_page));
                Ada.Exceptions.reraise_occurrence (failure);
            end;
            if mode = Idiomatic_Basic then
              tab_page.set_spacing (8);
            end if;
            attach_new_child (Guiyom.Widget.Widget_Access(tab_page),
              Guiyom.Widget.Widget_Access
                (Guiyom.Widget.Label.create (title)));
            attach_new_child (Guiyom.Widget.Widget_Access(tab_page),
              Guiyom.Widget.Widget_Access
                (Guiyom.Widget.Text_Field.create ("Example")));
          end;
        end loop;
      end;
    end if;

    app.basic_status_label := Guiyom.Widget.Label.create
      ("Actions report clicks; settings are not saved.");
    attach_new_child (Guiyom.Widget.Widget_Access(app.main_layout),
      Guiyom.Widget.Widget_Access(app.basic_status_label));
    actions := Guiyom.Widget.Layout.Row.create;
    attach_new_child (Guiyom.Widget.Widget_Access(app.main_layout),
      Guiyom.Widget.Widget_Access(actions));
    button := Guiyom.Widget.Button.create ("Apply");
    attach_new_child (Guiyom.Widget.Widget_Access(actions),
      Guiyom.Widget.Widget_Access(button));
    button.set_click_handler (on_reference_apply'access);
    button := Guiyom.Widget.Button.create ("Cancel");
    attach_new_child (Guiyom.Widget.Widget_Access(actions),
      Guiyom.Widget.Widget_Access(button));
    button.set_click_handler (on_reference_cancel'access);
    if mode = Idiomatic_Basic then
      app.main_layout.set_padding ((others => 12));
      app.main_layout.set_spacing (16);
      group.set_spacing (8);
      if dense then
        Guiyom.Widget.Layout.Flow.Object(radio_group.all).set_spacing (8);
      else
        Guiyom.Widget.Layout.Row.Object(radio_group.all).set_spacing (8);
      end if;
      content.set_spacing (8);
      actions.set_spacing (8);
    end if;
    app.win.set_visible (True);
  end build_reference;

  procedure build_reference_basic (mode : Reference_Basic_Mode) is
  begin
    build_reference (mode, dense => False);
  end build_reference_basic;

  procedure build_reference_dense (mode : Reference_Basic_Mode) is
  begin
    build_reference (mode, dense => True);
  end build_reference_dense;

end Guiyom_Demo;

with Guiyom.Text_Layout_Provider;
with Clair.Status;
-- ============================================================================
-- tests-file_dialog.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Text_Layout.Reference_Provider;
with Ada.Exceptions;
with Guiyom.Fonts;
with Guiyom.Render_Commands;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Label.Tester;
with Guiyom.Theme.Guiyom;
with Clair.Test.Assertions;
with Guiyom.Events;
with Guiyom.File_Dialog_State;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Session.Tester;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.File_Dialog;
with Guiyom.Widget.File_Dialog.Tester;
with Guiyom.Widget.List_View;
with Guiyom.Widget.Text_Field;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with System;
with System.Address_To_Access_Conversions;

package body Tests.File_Dialog is

  package State renames Guiyom.File_Dialog_State;
  package Dialog renames Guiyom.Widget.File_Dialog;
  package Dialog_Tester renames Guiyom.Widget.File_Dialog.Tester;

  use type Dialog.Completion_Kind;
  use type Clair.Status.Code;
  use type Dialog.Native_Path_Kind;
  use type Guiyom.Coord;
  use type Guiyom.Rational_Scale;
  use type Guiyom.Widget.Button.Button_Access;
  use type Guiyom.Widget.List_View.List_View_Access;
  use type Guiyom.Color_RGBA;
  use type Guiyom.Widget.Text_Field.Text_Field_Access;
  use type Guiyom.Widget.Widget_Access;
  use type State.Batch_Result;
  use type State.Listing_State;

  type Completion_Probe is record
    count : Natural := 0;
    kind  : Dialog.Completion_Kind := Dialog.Cancelled;
    path  : Dialog.Native_Path;
  end record;

  package Probe_Conversions is new System.Address_To_Access_Conversions
    (Completion_Probe);
  use type Probe_Conversions.Object_Pointer;

  procedure on_completion
    (result    : Dialog.Completion;
     user_data : System.Address)
  is
    probe : constant Probe_Conversions.Object_Pointer :=
      Probe_Conversions.To_Pointer (user_data);
  begin
    if probe = null then
      raise Program_Error with "File Dialog test completion probe is null";
    end if;

    probe.count := probe.count + 1;
    probe.kind  := result.kind;
    if result.kind = Dialog.Accepted then
      probe.path := result.path;
    end if;
  end on_completion;

  type Test_Fixture is limited record
    session             : aliased Guiyom.Session.Context;
    parent              : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    dialog              : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
    dialog_live         : Boolean := False;
  end record;

  procedure finalize (fixture : in out Test_Fixture);

  procedure initialize (fixture : in out Test_Fixture) is
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (fixture.session);
    fixture.session_initialized := True;
    fixture.parent := Guiyom.Widget.Window.create
                        (context             => fixture.session'unchecked_access,
                         initial_client_size =>
                           (width  => Guiyom.Extent(800),
                            height => Guiyom.Extent(600)),
                         title               => "File Dialog parent");
  exception
    when others =>
      finalize (fixture);
      raise;
  end initialize;

  procedure flush_widget_gc (fixture : in out Test_Fixture) is
  begin
    if fixture.session_initialized then
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test
        (fixture.session);
      Guiyom.Session.Tester.process_widget_gc_for_test (fixture.session);
    end if;
  end flush_widget_gc;

  procedure finalize (fixture : in out Test_Fixture) is
  begin
    if fixture.dialog_live and then not fixture.dialog.is_null then
      Guiyom.Widget.Window.destroy (fixture.dialog);
      fixture.dialog_live := False;
    end if;
    fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;

    if not fixture.parent.is_null then
      Guiyom.Widget.Window.destroy (fixture.parent);
    end if;

    if fixture.session_initialized then
      flush_widget_gc (fixture);
      Guiyom.Session.Reference_Runtime_Fixture.finalize (fixture.session);
      fixture.session_initialized := False;
    end if;
  end finalize;

  procedure append_root_items (items : in out State.Batch) is
  begin
    State.append
      (items,
       State.make_entry
         (State.make_posix_path ("/fixture/child"),
          "child",
          State.Directory_Entry));
    State.append
      (items,
       State.make_entry
         (State.make_posix_path ("/fixture/file.txt"),
          "file.txt",
          State.File_Entry));
    State.append
      (items,
       State.make_entry
         (State.make_posix_path ("/fixture/other"),
          "other",
          State.Other_Entry));
  end append_root_items;

  procedure open_dialog
    (fixture   : in out Test_Fixture;
     mode      : Dialog.Mode;
     directory : State.Native_Path;
     location  : String;
     items     : State.Batch;
     probe     : aliased in out Completion_Probe) is
  begin
    fixture.dialog := Dialog_Tester.create_deterministic_for_test
      (parent            => fixture.parent,
       dialog_mode       => mode,
       initial_directory => directory,
       display_location  => location,
       initial_items     => items,
       completion        => on_completion'access,
       user_data         => probe'address);
    fixture.dialog_live := True;
  end open_dialog;

  procedure dispatch_mouse_click
    (widget : not null Guiyom.Widget.Widget_Access;
     x      : Guiyom.Coord;
     y      : Guiyom.Coord)
  is
    press : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Press,
       button => (x => x, y => y, which => Guiyom.Events.Left, others => <>),
       others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Release,
       button => (x => x, y => y, which => Guiyom.Events.Left, others => <>),
       others => <>);
  begin
    widget.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
    widget.dispatch_event (Guiyom.Events.Mouse_Button_Release, release'access);
  end dispatch_mouse_click;

  procedure dispatch_standard_key
    (widget : not null Guiyom.Widget.Widget_Access;
     key    : Guiyom.Events.Standard_Key)
  is
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key  =>
         (logical_key => (standard => key, others => <>),
          others      => <>),
       others => <>);
  begin
    widget.dispatch_event (Guiyom.Events.Key_Press, press'access);
  end dispatch_standard_key;

  procedure click_button (button : not null Guiyom.Widget.Button.Button_Access) is
  begin
    dispatch_mouse_click
      (Guiyom.Widget.Widget_Access(button), 1, 1);
  end click_button;

  procedure release_widget (widget : in out Guiyom.Widget.Widget_Access) is
  begin
    if widget /= null then
      Guiyom.Widget.release_live (widget);
      widget := null;
    end if;
  end release_widget;

  procedure test_public_path_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    posix_bytes : constant String :=
      "/sdk/" & Character'Val (16#FF#) & "/entry";
    windows_units : constant Wide_String :=
      [Wide_Character'Val (16#0043#),
       Wide_Character'Val (16#003A#),
       Wide_Character'Val (16#005C#),
       Wide_Character'Val (16#D800#)];
    posix_path   : constant Dialog.Native_Path :=
      Dialog.make_posix_path (posix_bytes);
    windows_path : constant Dialog.Native_Path :=
      Dialog.make_windows_path (windows_units);
    empty_rejected      : Boolean := False;
    nul_rejected        : Boolean := False;
    wrong_kind_rejected : Boolean := False;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Dialog.kind_of (posix_path) = Dialog.Posix_Bytes and then
       Dialog.posix_bytes_of (posix_path) = posix_bytes,
       "Public File Dialog path must preserve exact POSIX byte identity.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Dialog.kind_of (windows_path) = Dialog.Windows_UTF16 and then
       Dialog.windows_units_of (windows_path) = windows_units,
       "Public File Dialog path must preserve exact Windows UTF-16 units.");

    begin
      declare
        ignored : constant Dialog.Native_Path := Dialog.make_posix_path ("");
        pragma Unreferenced (ignored);
      begin
        null;
      end;
    exception
      when Constraint_Error =>
        empty_rejected := True;
    end;

    begin
      declare
        ignored : constant Dialog.Native_Path :=
          Dialog.make_posix_path ("/bad" & Character'Val (0));
        pragma Unreferenced (ignored);
      begin
        null;
      end;
    exception
      when Constraint_Error =>
        nul_rejected := True;
    end;

    begin
      declare
        ignored : constant Wide_String :=
          Dialog.windows_units_of (posix_path);
        pragma Unreferenced (ignored);
      begin
        null;
      end;
    exception
      when Constraint_Error =>
        wrong_kind_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       empty_rejected and then nul_rejected and then wrong_kind_rejected,
       "Public File Dialog path constructors/accessors must reject invalid identity use.");
  end test_public_path_contract;

  procedure test_composition_focus_and_scale
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture      : Test_Fixture;
    root_items   : State.Batch;
    save_items   : State.Batch;
    probe        : aliased Completion_Probe;
    list         : Guiyom.Widget.List_View.List_View_Access := null;
    field        : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    window_widget : Guiyom.Widget.Widget_Access := null;
    focus_in     : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
    resize_event : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Window_Resize,
       resize =>
         (observation =>
            (source_generation => 0, rejected_show_revision => 0,
            sequence                      => 1,
             display_scale_numerator => 2,
             display_scale_denominator => 1,
             text_scale_factor_numerator => 1,
             text_scale_factor_denominator => 1,
             logical_extent_available       => True,
             logical_width                  => 800,
             logical_height                 => 600,
             physical_extent_available      => True,
             physical_width                 => 1_600,
             physical_height                => 1_200,
             presentation_available         => True,
             applied_size_control_revision  => 0)),
       others => <>);
    scale : Guiyom.Scale_Set;
    list_geometry : Guiyom.Rect;
  begin
    initialize (fixture);
    append_root_items (root_items);
    open_dialog
      (fixture,
       Dialog.Open_File,
       State.make_posix_path ("/fixture"),
       "/fixture",
       root_items,
       probe);

    Clair.Test.Assertions.assert_true
      (reporter,
       fixture.dialog.is_modal and then fixture.dialog.is_visible and then
       Dialog_Tester.root_child_count_for_test (fixture.dialog) = 4 and then
       Dialog_Tester.listing_state_for_test (fixture.dialog) = State.Ready,
       "Open mode must compose one visible modal location/list/feedback/action tree.");

    list := Dialog_Tester.retain_list_for_test (fixture.dialog);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.dialog, Guiyom.Events.Focus_In, focus_in'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Widget_Access(list).is_focused,
       "Open mode must focus its List_View when the dialog gains native focus.");

    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.dialog, Guiyom.Events.Window_Resize, resize_event'access);
    window_widget := Guiyom.Widget.Window.Tester.retain_widget_for_test
      (fixture.dialog);
    window_widget.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.finite_limit (800)),
        vertical   => (minimum => 0, maximum => Guiyom.finite_limit (600))));
    window_widget.arrange ((x => 0, y => 0, width => 800, height => 600));
    scale := Guiyom.Widget.Widget_Access(list).get_scales;
    list_geometry := Guiyom.Widget.Widget_Access(list).get_geometry;
    Clair.Test.Assertions.assert_true
      (reporter,
       scale.display_scale = (numerator => 2, denominator => 1) and then
       list_geometry.width > 0 and then list_geometry.height > 0 and then
       list_geometry.height < 600,
       "File Dialog composition must follow Window resize and display-scale state.");

    declare
      definition : constant Guiyom.Theme.Definition := Guiyom.Theme.Guiyom.dark;
      row, label : Guiyom.Widget.Widget_Access := null;
      batch : Guiyom.Render_Commands.Batch;
      color : Guiyom.Color_RGBA;
      font : Guiyom.Fonts.Description;
      ready : Boolean;
    begin
      fixture.dialog.set_theme (definition);
      list.set_selected_index (1);
      row := Guiyom.Widget.Tester.retain_child_for_test (list.all, 1);
      label := Guiyom.Widget.Tester.retain_child_for_test (row.all, 1);
      list.draw (batch);
      Guiyom.Widget.Label.Tester.capture_layout_state_for_test
        (Guiyom.Widget.Label.Object(label.all), color, font, ready);
      Clair.Test.Assertions.assert_true
        (reporter, ready and then color = definition.palette.selection_fg,
         "Dark directory selection uses the paired selection foreground.");
      Guiyom.Render_Commands.clear (batch);
      list.set_selected_index (2);
      list.draw (batch);
      Guiyom.Widget.Label.Tester.capture_layout_state_for_test
        (Guiyom.Widget.Label.Object(label.all), color, font, ready);
      Clair.Test.Assertions.assert_true
        (reporter, ready and then
         color = definition.palette.item_fg(Guiyom.Theme.Normal),
         "Directory foreground changes without rebinding pooled Labels.");
      Guiyom.Render_Commands.clear (batch);
      Clair.Test.Assertions.assert_true
        (reporter, label.get_x >= 4 and then
         label.get_width + 2 * label.get_x = row.get_width,
         "Directory content is arranged inside selection surface insets.");
      Guiyom.Widget.Label.Object(label.all).set_text
        ("A long directory name with words that must wrap inside the row");
      row.measure
        ((horizontal => (0, Guiyom.finite_limit (240)),
          vertical => (0, Guiyom.unbounded_limit)));
      declare
        wide_height : constant Guiyom.Extent := label.get_measure_result.preferred.height;
      begin
        row.measure
          ((horizontal => (0, Guiyom.finite_limit (80)),
            vertical => (0, Guiyom.unbounded_limit)));
        Clair.Test.Assertions.assert_true
          (reporter, label.get_measure_result.preferred.height > wide_height,
           "Directory content is measured at the reduced width and wraps.");
      end;
      row.arrange ((0, 0, 3, 36));
      Clair.Test.Assertions.assert_true
        (reporter, label.get_x = 1 and then label.get_width = 1 and then
         row.get_width = 3 and then row.get_height = 36,
         "Tiny directory allocation clamps content inset without enlarging row.");
      release_widget (label);
      release_widget (row);
    exception
      when failure : others =>
        declare
          primary : Ada.Exceptions.Exception_Occurrence;
        begin
          Ada.Exceptions.Save_Occurrence (primary, failure);
          begin Guiyom.Render_Commands.clear (batch);
          exception when others => null; end;
          begin
            if label /= null then release_widget (label); end if;
          exception when others => null; end;
          begin
            if row /= null then release_widget (row); end if;
          exception when others => null; end;
          Ada.Exceptions.Reraise_Occurrence (primary);
        end;
    end;

    release_widget (window_widget);
    declare
      retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(list);
    begin
      release_widget (retained);
      list := null;
    end;
    Guiyom.Widget.Window.destroy (fixture.dialog);
    fixture.dialog_live := False;
    flush_widget_gc (fixture);

    open_dialog
      (fixture,
       Dialog.Save_File,
       State.make_posix_path ("/save"),
       "/save",
       save_items,
       probe);
    Clair.Test.Assertions.assert_true
      (reporter,
       Dialog_Tester.root_child_count_for_test (fixture.dialog) = 5,
       "Save mode must add exactly one filename Text_Field.");
    field := Dialog_Tester.retain_filename_field_for_test (fixture.dialog);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.dialog, Guiyom.Events.Focus_In, focus_in'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       field /= null and then Guiyom.Widget.Widget_Access(field).is_focused,
       "Save mode must focus its filename Text_Field.");

    declare
      retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(field);
    begin
      release_widget (retained);
      field := null;
    end;
    finalize (fixture);
  exception
    when others =>
      if window_widget /= null then
        release_widget (window_widget);
      end if;
      if list /= null then
        declare
          retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(list);
        begin
          release_widget (retained);
        end;
      end if;
      if field /= null then
        declare
          retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(field);
        begin
          release_widget (retained);
        end;
      end if;
      finalize (fixture);
      raise;
  end test_composition_focus_and_scale;

  procedure test_mouse_navigation_up_and_keyboard_acceptance
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture    : Test_Fixture;
    root_items : State.Batch;
    child_items : State.Batch;
    reload_items : State.Batch;
    probe      : aliased Completion_Probe;
    list       : Guiyom.Widget.List_View.List_View_Access := null;
    up_button  : Guiyom.Widget.Button.Button_Access := null;
    primary    : Guiyom.Widget.Button.Button_Access := null;
    batch_result : State.Batch_Result;
  begin
    initialize (fixture);
    append_root_items (root_items);
    open_dialog
      (fixture,
       Dialog.Open_File,
       State.make_posix_path ("/fixture"),
       "/fixture",
       root_items,
       probe);

    list := Dialog_Tester.retain_list_for_test (fixture.dialog);
    list.arrange ((x => 0, y => 0, width => 400, height => 120));
    dispatch_mouse_click (Guiyom.Widget.Widget_Access(list), 10, 18);
    Clair.Test.Assertions.assert_true
      (reporter,
       State.posix_bytes_of
         (Dialog_Tester.current_directory_for_test (fixture.dialog)) =
           "/fixture" and then
       Dialog_Tester.listing_state_for_test (fixture.dialog) = State.Ready and then
       Dialog_Tester.selected_index_for_test (fixture.dialog) = 1 and then
       probe.count = 0,
       "One pointer click must select a directory without navigating or completing.");

    primary := Dialog_Tester.retain_primary_button_for_test (fixture.dialog);
    click_button (primary);
    Clair.Test.Assertions.assert_true
      (reporter,
       State.posix_bytes_of
         (Dialog_Tester.current_directory_for_test (fixture.dialog)) =
           "/fixture/child" and then
       Dialog_Tester.listing_state_for_test (fixture.dialog) = State.Loading and then
       Dialog_Tester.parent_available_for_test (fixture.dialog) and then
       Dialog_Tester.selected_index_for_test (fixture.dialog) = 0 and then
       probe.count = 0,
       "Open on a selected directory must start a fresh child generation.");

    State.append
      (child_items,
       State.make_entry
         (State.make_posix_path ("/fixture/child/inside.txt"),
          "inside.txt",
          State.File_Entry));
    Dialog_Tester.publish_current_batch_for_test
      (fixture.dialog, child_items, True, batch_result);
    Clair.Test.Assertions.assert_true
      (reporter,
       batch_result = State.Applied and then
       Dialog_Tester.listing_state_for_test (fixture.dialog) = State.Ready,
       "The deterministic child generation must accept a bounded current batch.");

    up_button := Dialog_Tester.retain_up_button_for_test (fixture.dialog);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Widget_Access(up_button).is_visible,
       "Child navigation must expose the Up action.");
    click_button (up_button);
    Clair.Test.Assertions.assert_true
      (reporter,
       State.posix_bytes_of
         (Dialog_Tester.current_directory_for_test (fixture.dialog)) = "/fixture" and then
       Dialog_Tester.listing_state_for_test (fixture.dialog) = State.Loading and then
       not Dialog_Tester.parent_available_for_test (fixture.dialog),
       "Up must restore the exact prior directory without process-CWD state.");

    declare
      retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(up_button);
    begin
      release_widget (retained);
      up_button := null;
    end;

    append_root_items (reload_items);
    Dialog_Tester.publish_current_batch_for_test
      (fixture.dialog, reload_items, True, batch_result);
    Clair.Test.Assertions.assert_true
      (reporter,
       batch_result = State.Applied,
       "The restored directory must accept its new generation listing.");

    list.reload;
    dispatch_mouse_click (Guiyom.Widget.Widget_Access(list), 10, 58);
    Clair.Test.Assertions.assert_true
      (reporter,
       list.get_selected_index = 2 and then
       Dialog_Tester.selected_index_for_test (fixture.dialog) = 2 and then
       probe.count = 0 and then
       State.posix_bytes_of
         (Dialog_Tester.current_directory_for_test (fixture.dialog)) = "/fixture",
       "One pointer click on a file must select it without acting like Open.");

    dispatch_standard_key
      (Guiyom.Widget.Widget_Access(list), Guiyom.Events.Standard_Enter);
    fixture.dialog_live := False;
    fixture.dialog      := Guiyom.Widget.Window.NULL_HANDLE;
    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 1 and then probe.kind = Dialog.Accepted and then
       Dialog.kind_of (probe.path) = Dialog.Posix_Bytes and then
       Dialog.posix_bytes_of (probe.path) = "/fixture/file.txt",
       "Enter activation in Open mode must publish the exact selected file once.");

    declare
      retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(primary);
    begin
      release_widget (retained);
      primary := null;
    end;
    declare
      retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(list);
    begin
      release_widget (retained);
      list := null;
    end;
    flush_widget_gc (fixture);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.z_order_window_count (fixture.session),
       1,
       "Open acceptance must retire only the modal File Dialog Window.");

    finalize (fixture);
  exception
    when others =>
      if primary /= null then
        declare
          retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(primary);
        begin
          release_widget (retained);
        end;
      end if;
      if up_button /= null then
        declare
          retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(up_button);
        begin
          release_widget (retained);
        end;
      end if;
      if list /= null then
        declare
          retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(list);
        begin
          release_widget (retained);
        end;
      end if;
      finalize (fixture);
      raise;
  end test_mouse_navigation_up_and_keyboard_acceptance;

  procedure test_mode_specific_primary_actions
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture     : Test_Fixture;
    empty_items : State.Batch;
    select_items : State.Batch;
    save_probe  : aliased Completion_Probe;
    select_probe : aliased Completion_Probe;
    field       : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    primary     : Guiyom.Widget.Button.Button_Access := null;
    list        : Guiyom.Widget.List_View.List_View_Access := null;
  begin
    initialize (fixture);
    open_dialog
      (fixture,
       Dialog.Save_File,
       State.make_posix_path ("/save"),
       "/save",
       empty_items,
       save_probe);

    field   := Dialog_Tester.retain_filename_field_for_test (fixture.dialog);
    primary := Dialog_Tester.retain_primary_button_for_test (fixture.dialog);
    click_button (primary);
    Clair.Test.Assertions.assert_true
      (reporter,
       save_probe.count = 0 and then
       Dialog_Tester.feedback_visible_for_test (fixture.dialog),
       "Save mode must reject an empty filename without terminal completion.");

    field.set_text ("new.txt");
    click_button (primary);
    fixture.dialog_live := False;
    fixture.dialog      := Guiyom.Widget.Window.NULL_HANDLE;
    Clair.Test.Assertions.assert_true
      (reporter,
       save_probe.count = 1 and then save_probe.kind = Dialog.Accepted and then
       Dialog.posix_bytes_of (save_probe.path) = "/save/new.txt",
       "Save mode must join the typed UTF-8 filename onto canonical POSIX identity.");

    declare
      retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(primary);
    begin
      release_widget (retained);
      primary := null;
    end;
    declare
      retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(field);
    begin
      release_widget (retained);
      field := null;
    end;
    flush_widget_gc (fixture);

    State.append
      (select_items,
       State.make_entry
         (State.make_posix_path ("/select/dir"), "dir", State.Directory_Entry));
    State.append
      (select_items,
       State.make_entry
         (State.make_posix_path ("/select/file"), "file", State.File_Entry));
    open_dialog
      (fixture,
       Dialog.Select_Directory,
       State.make_posix_path ("/select"),
       "/select",
       select_items,
       select_probe);

    list    := Dialog_Tester.retain_list_for_test (fixture.dialog);
    primary := Dialog_Tester.retain_primary_button_for_test (fixture.dialog);
    list.arrange ((x => 0, y => 0, width => 400, height => 120));
    dispatch_mouse_click (Guiyom.Widget.Widget_Access(list), 10, 58);
    click_button (primary);
    Clair.Test.Assertions.assert_true
      (reporter,
       select_probe.count = 0 and then
       Dialog_Tester.feedback_visible_for_test (fixture.dialog),
       "Select Directory mode must not accept a selected file.");

    dispatch_mouse_click (Guiyom.Widget.Widget_Access(list), 10, 18);
    Clair.Test.Assertions.assert_true
      (reporter,
       select_probe.count = 0 and then
       list.get_selected_index = 1 and then
       Dialog_Tester.selected_index_for_test (fixture.dialog) = 1,
       "One pointer click in Select Directory mode must only select the directory.");
    click_button (primary);
    fixture.dialog_live := False;
    fixture.dialog      := Guiyom.Widget.Window.NULL_HANDLE;
    Clair.Test.Assertions.assert_true
      (reporter,
       select_probe.count = 1 and then select_probe.kind = Dialog.Accepted and then
       Dialog.posix_bytes_of (select_probe.path) = "/select/dir",
       "Select Directory primary action must return the canonical selected directory.");

    declare
      retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(primary);
    begin
      release_widget (retained);
      primary := null;
    end;
    declare
      retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(list);
    begin
      release_widget (retained);
      list := null;
    end;
    finalize (fixture);
  exception
    when others =>
      if primary /= null then
        declare
          retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(primary);
        begin
          release_widget (retained);
        end;
      end if;
      if field /= null then
        declare
          retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(field);
        begin
          release_widget (retained);
        end;
      end if;
      if list /= null then
        declare
          retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(list);
        begin
          release_widget (retained);
        end;
      end if;
      finalize (fixture);
      raise;
  end test_mode_specific_primary_actions;

  procedure test_construction_rollback_and_windows_save_identity
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture       : Test_Fixture;
    empty_items   : State.Batch;
    first_probe   : aliased Completion_Probe;
    second_probe  : aliased Completion_Probe;
    windows_probe : aliased Completion_Probe;
    candidate     : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    rejected      : Boolean := False;
    close_event   : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Window_Close, others => <>);
    field         : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    primary       : Guiyom.Widget.Button.Button_Access := null;
  begin
    initialize (fixture);

    begin
      candidate := Dialog_Tester.create_deterministic_for_test
        (parent            => fixture.parent,
         dialog_mode       => Dialog.Open_File,
         initial_directory => State.make_posix_path ("/invalid"),
         display_location  => "",
         initial_items     => empty_items,
         completion        => on_completion'access,
         user_data         => first_probe'address);
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    if not candidate.is_null then
      Guiyom.Widget.Window.destroy (candidate);
    end if;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then
       Guiyom.Session.Tester.z_order_window_count (fixture.session) = 1,
       "Invalid File Dialog presentation input must fail before Window allocation.");

    rejected := False;
    begin
      candidate := Dialog.create
        (parent            => fixture.parent,
         dialog_mode       => Dialog.Open_File,
         initial_directory => Dialog.make_posix_path ("relative/path"),
         completion        => on_completion'access,
         user_data         => first_probe'address);
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    if not candidate.is_null then
      Guiyom.Widget.Window.destroy (candidate);
    end if;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then first_probe.count = 0 and then
       Guiyom.Session.Tester.z_order_window_count (fixture.session) = 1,
       "Public File Dialog create must reject a non-native absolute initial path without publishing completion.");

    open_dialog
      (fixture,
       Dialog.Open_File,
       State.make_posix_path ("/first"),
       "/first",
       empty_items,
       first_probe);

    rejected := False;
    begin
      candidate := Dialog_Tester.create_deterministic_for_test
        (parent            => fixture.parent,
         dialog_mode       => Dialog.Open_File,
         initial_directory => State.make_posix_path ("/second"),
         display_location  => "/second",
         initial_items     => empty_items,
         completion        => on_completion'access,
         user_data         => second_probe'address);
    exception
      when Program_Error =>
        rejected := True;
    end;
    if not candidate.is_null then
      Guiyom.Widget.Window.destroy (candidate);
    end if;
    flush_widget_gc (fixture);
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then second_probe.count = 0 and then
       Guiyom.Session.Tester.z_order_window_count (fixture.session) = 2,
       "Modal conflict must roll back the unpublished second File Dialog tree.");

    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.dialog, Guiyom.Events.Window_Close, close_event'access);
    fixture.dialog_live := False;
    fixture.dialog      := Guiyom.Widget.Window.NULL_HANDLE;
    flush_widget_gc (fixture);

    open_dialog
      (fixture,
       Dialog.Save_File,
       State.make_windows_path (Wide_String'("C:\work")),
       "C:\work",
       empty_items,
       windows_probe);
    field   := Dialog_Tester.retain_filename_field_for_test (fixture.dialog);
    primary := Dialog_Tester.retain_primary_button_for_test (fixture.dialog);
    field.set_text ("new.txt");
    click_button (primary);
    fixture.dialog_live := False;
    fixture.dialog      := Guiyom.Widget.Window.NULL_HANDLE;

    Clair.Test.Assertions.assert_true
      (reporter,
       windows_probe.count = 1 and then windows_probe.kind = Dialog.Accepted and then
       Dialog.kind_of (windows_probe.path) = Dialog.Windows_UTF16 and then
       Dialog.windows_units_of (windows_probe.path) =
         Wide_String'("C:\work\new.txt"),
       "Save mode must preserve canonical Windows UTF-16 identity while joining text.");

    declare
      retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(primary);
    begin
      release_widget (retained);
      primary := null;
    end;
    declare
      retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(field);
    begin
      release_widget (retained);
      field := null;
    end;
    finalize (fixture);
  exception
    when others =>
      if primary /= null then
        declare
          retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(primary);
        begin
          release_widget (retained);
        end;
      end if;
      if field /= null then
        declare
          retained : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(field);
        begin
          release_widget (retained);
        end;
      end if;
      if not candidate.is_null then
        Guiyom.Widget.Window.destroy (candidate);
      end if;
      finalize (fixture);
      raise;
  end test_construction_rollback_and_windows_save_identity;

  procedure test_close_cancel_focus_return_and_repeated_lifetime
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture       : Test_Fixture;
    empty_items   : State.Batch;
    probe         : aliased Completion_Probe;
    parent_button : Guiyom.Widget.Button.Button_Access := null;
    cancel_button : Guiyom.Widget.Button.Button_Access := null;
    focus_in      : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
    focus_out     : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_Out, others => <>);
    close_event   : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Window_Close, others => <>);
    pending_before : Natural;
  begin
    initialize (fixture);
    parent_button := Guiyom.Widget.Button.create ("Parent focus");
    fixture.parent.add_child (Guiyom.Widget.Widget_Access(parent_button));
    fixture.parent.request_widget_focus
      (Guiyom.Widget.Widget_Access(parent_button));
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.parent, Guiyom.Events.Focus_In, focus_in'access);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.parent, Guiyom.Events.Focus_Out, focus_out'access);

    pending_before := Guiyom.Session.Tester.pending_widget_gc_count (fixture.session);

    open_dialog
      (fixture,
       Dialog.Open_File,
       State.make_posix_path ("/close"),
       "/close",
       empty_items,
       probe);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.dialog, Guiyom.Events.Window_Close, close_event'access);
    fixture.dialog_live := False;
    fixture.dialog      := Guiyom.Widget.Window.NULL_HANDLE;
    flush_widget_gc (fixture);

    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 1 and then probe.kind = Dialog.Cancelled and then
       Guiyom.Session.Tester.z_order_window_count (fixture.session) = 1 and then
       Guiyom.Session.Tester.pending_widget_gc_count (fixture.session) =
         pending_before,
       "Native Window close must publish Cancelled and release its dialog-root hold.");

    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.parent, Guiyom.Events.Focus_In, focus_in'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       parent_button.is_focused,
       "Closing File Dialog must preserve the parent's Window-local focus target.");

    for iteration in 1 .. 16 loop
      open_dialog
        (fixture,
         Dialog.Open_File,
         State.make_posix_path ("/repeat"),
         "/repeat",
         empty_items,
         probe);
      cancel_button := Dialog_Tester.retain_cancel_button_for_test (fixture.dialog);
      click_button (cancel_button);
      fixture.dialog_live := False;
      fixture.dialog      := Guiyom.Widget.Window.NULL_HANDLE;

      declare
        retained : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(cancel_button);
      begin
        release_widget (retained);
        cancel_button := null;
      end;
      flush_widget_gc (fixture);

      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         Guiyom.Session.Tester.z_order_window_count (fixture.session),
         1,
         "Repeated Cancel must leave only the parent Window at iteration" &
           Positive'image (iteration) & ".");
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 17 and then probe.kind = Dialog.Cancelled and then
       Guiyom.Session.Tester.pending_widget_gc_count (fixture.session) = pending_before,
       "Repeated File Dialog cancellation must not retain completion or Widget GC state.");

    finalize (fixture);
  exception
    when others =>
      if cancel_button /= null then
        declare
          retained : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(cancel_button);
        begin
          release_widget (retained);
        end;
      end if;
      finalize (fixture);
      raise;
  end test_close_cancel_focus_return_and_repeated_lifetime;

  procedure test_directory_item_initialization_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    items : State.Batch;
    probe : aliased Completion_Probe;
    list : Guiyom.Widget.List_View.List_View_Access := null;
    before, failed_state, after : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    failed, retry_rejected : Boolean := False;
    provider : constant Guiyom.Text_Layout_Provider.Provider_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_provider;
    acquired : Boolean := False;
    status : Clair.Status.Code;
  begin
    before := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    status := provider.acquire;
    if status /= Clair.Status.OK then
      raise Program_Error with "Directory test provider acquire failed";
    end if;
    acquired := True;
    initialize (fixture);
    append_root_items (items);
    open_dialog
      (fixture, Dialog.Open_File, State.make_posix_path ("/fixture"),
       "/fixture", items, probe);
    list := Dialog_Tester.retain_list_for_test (fixture.dialog);
    Guiyom.Widget.bind_text_layout_factory
      (list.all, Guiyom.Text_Layout.Reference_Provider.get_factory);
    Guiyom.Text_Layout.Reference_Provider.fail_create_on
      (Guiyom.Text_Layout.Reference_Provider.diagnostics.create_attempts + 1,
       out_of_memory => True);
    begin
      list.arrange ((0, 0, 120, 72));
    exception
      when Storage_Error => failed := True;
    end;
    Guiyom.Text_Layout.Reference_Provider.fail_create_on (0);
    failed_state := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    begin
      list.arrange ((0, 0, 120, 72));
    exception
      when Program_Error => retry_rejected := True;
    end;
    after := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter, failed and then retry_rejected and then
       after.create_attempts = failed_state.create_attempts,
       "Failed adopted directory item retains one obligation and blocks rebinding allocation." &
       " failed=" & failed'Image & " rejected=" & retry_rejected'Image &
       " attempts=" & failed_state.create_attempts'Image & "->" & after.create_attempts'Image);
    declare
      held : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(list);
    begin
      list := null;
      release_widget (held);
    end;
    finalize (fixture);
    acquired := False;
    status := provider.release;
    if status /= Clair.Status.OK then
      raise Program_Error with "Directory test provider release failed";
    end if;
    after := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter, after.live_layouts = before.live_layouts and then
       after.live_paragraph_resources = before.live_paragraph_resources and then
       after.provider_references = before.provider_references,
       "Directory failed attachment drains known owned resources on teardown.");
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        Guiyom.Text_Layout.Reference_Provider.fail_create_on (0);
        if list /= null then
          declare
            held : constant Guiyom.Widget.Widget_Access :=
              Guiyom.Widget.Widget_Access(list);
          begin
            list := null;
            begin Guiyom.Widget.release_live (held);
            exception when others => null; end;
          end;
        end if;
        begin finalize (fixture); exception when others => null; end;
        if acquired then
          acquired := False;
          begin status := provider.release; exception when others => null; end;
        end if;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end test_directory_item_initialization_failure;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Adopted directory item initialization failure",
       test_directory_item_initialization_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog public lossless path contract",
       test_public_path_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog composition focus resize and scale",
       test_composition_focus_and_scale'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog pointer selection primary navigation and keyboard acceptance",
       test_mouse_navigation_up_and_keyboard_acceptance'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog mode-specific primary actions",
       test_mode_specific_primary_actions'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog construction rollback and Windows save identity",
       test_construction_rollback_and_windows_save_identity'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog close cancel focus return and repeated lifetime",
       test_close_cancel_focus_return_and_repeated_lifetime'access);
  end run;

end Tests.File_Dialog;

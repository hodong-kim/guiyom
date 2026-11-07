-- ============================================================================
-- guiyom_demo.ads
-- Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;
with Clair.Event_Loop;
with Guiyom.Actions;
with Guiyom.Adapters;
with Guiyom.Default_Runtime;
with Guiyom.Fonts;
with Guiyom.Menus;
with Guiyom.Session;
with Guiyom.Systray;
with Guiyom.Widget;
with Guiyom.Widget.Context_Menu;
with Guiyom.Widget.File_Dialog;
with Guiyom.Widget.Label;
with Guiyom.Widget.Layout.Column;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.Layout.Stack;
with Guiyom.Widget.Menu_Bar;
with Guiyom.Widget.Progress_Bar;
with Guiyom.Widget.Radio_Button;
with Guiyom.Widget.Scroll;
with Guiyom.Widget.Scroll_Viewport;
with Guiyom.Widget.Tab_View;
with Guiyom.Widget.Text_Editor;
with Guiyom.Widget.Window;

package Guiyom_Demo is

  DEMO_LICENSE_NOTICE : constant String :=
    "License Notice" &
    ASCII.LF &
    "" &
    ASCII.LF &
    "Representative license examples for visual review of this dialog" &
    "." &
    ASCII.LF &
    "This is not a complete redistribution notice and does not licens" &
    "e Guiyom." &
    ASCII.LF &
    "The original example texts follow unchanged." &
    ASCII.LF &
    "" &
    ASCII.LF &
    "0BSD example (YEAR, AUTHOR and EMAIL are template placeholders)" &
    ASCII.LF &
    "" &
    ASCII.LF &
    "Copyright (C) YEAR by AUTHOR EMAIL" &
    ASCII.LF &
    "" &
    ASCII.LF &
    "Permission to use, copy, modify, and/or distribute this software" &
    " for any purpose with or without fee is hereby granted." &
    ASCII.LF &
    "" &
    ASCII.LF &
    "THE SOFTWARE IS PROVIDED ""AS IS"" AND THE AUTHOR DISCLAIMS ALL WA" &
    "RRANTIES WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARR" &
    "ANTIES OF MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUT" &
    "HOR BE LIABLE FOR ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIA" &
    "L DAMAGES OR ANY DAMAGES WHATSOEVER RESULTING FROM LOSS OF USE, " &
    "DATA OR PROFITS, WHETHER IN AN ACTION OF CONTRACT, NEGLIGENCE OR" &
    " OTHER TORTIOUS ACTION, ARISING OUT OF OR IN CONNECTION WITH THE" &
    " USE OR PERFORMANCE OF THIS SOFTWARE." &
    ASCII.LF &
    "" &
    ASCII.LF &
    "Skia license example" &
    ASCII.LF &
    "" &
    ASCII.LF &
    "Copyright (c) 2011 Google Inc. All rights reserved." &
    ASCII.LF &
    "" &
    ASCII.LF &
    "Redistribution and use in source and binary forms, with or witho" &
    "ut" &
    ASCII.LF &
    "modification, are permitted provided that the following conditio" &
    "ns are" &
    ASCII.LF &
    "met:" &
    ASCII.LF &
    "" &
    ASCII.LF &
    "  * Redistributions of source code must retain the above copyrig" &
    "ht" &
    ASCII.LF &
    "    notice, this list of conditions and the following disclaimer" &
    "." &
    ASCII.LF &
    "" &
    ASCII.LF &
    "  * Redistributions in binary form must reproduce the above copy" &
    "right" &
    ASCII.LF &
    "    notice, this list of conditions and the following disclaimer" &
    " in" &
    ASCII.LF &
    "    the documentation and/or other materials provided with the" &
    ASCII.LF &
    "    distribution." &
    ASCII.LF &
    "" &
    ASCII.LF &
    "  * Neither the name of the copyright holder nor the names of it" &
    "s" &
    ASCII.LF &
    "    contributors may be used to endorse or promote products deri" &
    "ved" &
    ASCII.LF &
    "    from this software without specific prior written permission" &
    "." &
    ASCII.LF &
    "" &
    ASCII.LF &
    "THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUT" &
    "ORS" &
    ASCII.LF &
    """AS IS"" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NO" &
    "T" &
    ASCII.LF &
    "LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNES" &
    "S FOR" &
    ASCII.LF &
    "A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYR" &
    "IGHT" &
    ASCII.LF &
    "OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDE" &
    "NTAL," &
    ASCII.LF &
    "SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT" &
    ASCII.LF &
    "LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF" &
    " USE," &
    ASCII.LF &
    "DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND O" &
    "N ANY" &
    ASCII.LF &
    "THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR T" &
    "ORT" &
    ASCII.LF &
    "(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF TH" &
    "E USE" &
    ASCII.LF &
    "OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAM" &
    "AGE." &
    ASCII.LF &
    "" &
    ASCII.LF &
    "HarfBuzz license example" &
    ASCII.LF &
    "" &
    ASCII.LF &
    "HarfBuzz is licensed under the so-called ""Old MIT"" license.  Det" &
    "ails follow." &
    ASCII.LF &
    "For parts of HarfBuzz that are licensed under different licenses" &
    " see individual" &
    ASCII.LF &
    "files names COPYING in subdirectories where applicable." &
    ASCII.LF &
    "" &
    ASCII.LF &
    "Copyright © 2010-2022  Google, Inc." &
    ASCII.LF &
    "Copyright © 2015-2020  Ebrahim Byagowi" &
    ASCII.LF &
    "Copyright © 2019,2020  Facebook, Inc." &
    ASCII.LF &
    "Copyright © 2012,2015  Mozilla Foundation" &
    ASCII.LF &
    "Copyright © 2011  Codethink Limited" &
    ASCII.LF &
    "Copyright © 2008,2010  Nokia Corporation and/or its subsidiary(-" &
    "ies)" &
    ASCII.LF &
    "Copyright © 2009  Keith Stribley" &
    ASCII.LF &
    "Copyright © 2011  Martin Hosken and SIL International" &
    ASCII.LF &
    "Copyright © 2007  Chris Wilson" &
    ASCII.LF &
    "Copyright © 2005,2006,2020,2021,2022,2023  Behdad Esfahbod" &
    ASCII.LF &
    "Copyright © 2004,2007,2008,2009,2010,2013,2021,2022,2023  Red Ha" &
    "t, Inc." &
    ASCII.LF &
    "Copyright © 1998-2005  David Turner and Werner Lemberg" &
    ASCII.LF &
    "Copyright © 2016  Igalia S.L." &
    ASCII.LF &
    "Copyright © 2022  Matthias Clasen" &
    ASCII.LF &
    "Copyright © 2018,2021  Khaled Hosny" &
    ASCII.LF &
    "Copyright © 2018,2019,2020  Adobe, Inc" &
    ASCII.LF &
    "Copyright © 2013-2015  Alexei Podtelezhnikov" &
    ASCII.LF &
    "" &
    ASCII.LF &
    "For full copyright notices consult the individual files in the p" &
    "ackage." &
    ASCII.LF &
    "" &
    ASCII.LF &
    "" &
    ASCII.LF &
    "Permission is hereby granted, without written agreement and with" &
    "out" &
    ASCII.LF &
    "license or royalty fees, to use, copy, modify, and distribute th" &
    "is" &
    ASCII.LF &
    "software and its documentation for any purpose, provided that th" &
    "e" &
    ASCII.LF &
    "above copyright notice and the following two paragraphs appear i" &
    "n" &
    ASCII.LF &
    "all copies of this software." &
    ASCII.LF &
    "" &
    ASCII.LF &
    "IN NO EVENT SHALL THE COPYRIGHT HOLDER BE LIABLE TO ANY PARTY FO" &
    "R" &
    ASCII.LF &
    "DIRECT, INDIRECT, SPECIAL, INCIDENTAL, OR CONSEQUENTIAL DAMAGES" &
    ASCII.LF &
    "ARISING OUT OF THE USE OF THIS SOFTWARE AND ITS DOCUMENTATION, E" &
    "VEN" &
    ASCII.LF &
    "IF THE COPYRIGHT HOLDER HAS BEEN ADVISED OF THE POSSIBILITY OF S" &
    "UCH" &
    ASCII.LF &
    "DAMAGE." &
    ASCII.LF &
    "" &
    ASCII.LF &
    "THE COPYRIGHT HOLDER SPECIFICALLY DISCLAIMS ANY WARRANTIES, INCL" &
    "UDING," &
    ASCII.LF &
    "BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AN" &
    "D" &
    ASCII.LF &
    "FITNESS FOR A PARTICULAR PURPOSE.  THE SOFTWARE PROVIDED HEREUND" &
    "ER IS" &
    ASCII.LF &
    "ON AN ""AS IS"" BASIS, AND THE COPYRIGHT HOLDER HAS NO OBLIGATION " &
    "TO" &
    ASCII.LF &
    "PROVIDE MAINTENANCE, SUPPORT, UPDATES, ENHANCEMENTS, OR MODIFICA" &
    "TIONS." &
    ASCII.LF &
    "" &
    ASCII.LF;

  type Page_Id is
    (Overview_Page,
     Basics_Page,
     Text_Editor_Page,
     Selection_Page,
     Progress_Scroll_Page,
     List_Page,
     Images_Page,
     Layouts_Page,
     Menus_Dialogs_Page,
     Theme_Page,
     Tab_View_Page,
     Framework_Page);

  type Demo_Adapter is new Guiyom.Adapters.Immutable_Label_List_Adapter with null record;

  overriding procedure retain (self : in out Demo_Adapter);
  overriding procedure release (self : in out Demo_Adapter);

  overriding function get_item_count (self : Demo_Adapter) return Natural;

  overriding function create_widget (self : Demo_Adapter)
  return Guiyom.Widget.Widget_Access;

  overriding procedure bind_widget
    (self   : Demo_Adapter;
     widget : Guiyom.Widget.Widget_Access;
     index  : Positive);

  type Page_Array is array (Page_Id) of Guiyom.Widget.Widget_Access;

  type Semantic_Label_Array is array (Guiyom.Fonts.Semantic_Size) of
    Guiyom.Widget.Label.Label_Access;

  protected type Manual_Dialog_Activity is
    function available return Boolean;
    procedure set_active
      (value    : Guiyom.Widget.Window.Handle;
       accepted : out Boolean);
    procedure begin_completion (update_ui : out Boolean);
    procedure end_completion;
    procedure begin_shutdown (value : out Guiyom.Widget.Window.Handle);
    entry wait_for_callbacks;
  private
    active              : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    shutting_down       : Boolean := False;
    callbacks_in_flight : Natural := 0;
  end Manual_Dialog_Activity;

  type App_Context is limited record
    asset_directory : Guiyom.Widget.File_Dialog.Native_Path;
    main_loop       : aliased Clair.Event_Loop.Context;
    runtime_owner   : Guiyom.Default_Runtime.Owner;
    runtime         : Guiyom.Default_Runtime.Runtime_Access := null;
    session         : aliased Guiyom.Session.Context;
    systray         : Guiyom.Systray.Context;
    systray_ready   : Boolean := False;

    -- Sticky for this App_Context lifetime, including close before run starts.
    close_requested       : Boolean := False;
    current_theme_is_dark : Boolean := False;
    win                   : Guiyom.Widget.Window.Handle;
    main_layout           : Guiyom.Widget.Layout.Column.Column_Access;
    menu_bar              : Guiyom.Widget.Menu_Bar.Menu_Bar_Access;
    main_area             : Guiyom.Widget.Layout.Row.Row_Access;
    sidebar               : Guiyom.Widget.Layout.Column.Column_Access;
    content               : Guiyom.Widget.Layout.Stack.Stack_Access;
    pages                 : Page_Array := [others => null];

    selection_radio_group : aliased Guiyom.Widget.Radio_Button.Group;
    theme_radio_group     : aliased Guiyom.Widget.Radio_Button.Group;
    manual_scroll         : aliased Guiyom.Widget.Scroll.Context;
    adapter               : aliased Demo_Adapter;

    top_model           : Guiyom.Menus.Menu_Model_Access := null;
    ctx_menu            : Guiyom.Menus.Menu_Model_Access := null;
    preview_menu        : Guiyom.Menus.Menu_Model_Access := null;
    ctx_menu_attachment : aliased Guiyom.Widget.Context_Menu.Attachment;
    demo_action         : Guiyom.Actions.Action_Access := null;

    basic_status_label        : Guiyom.Widget.Label.Label_Access := null;
    hyperlink_status_label    : Guiyom.Widget.Label.Label_Access := null;
    image_button_status_label : Guiyom.Widget.Label.Label_Access := null;
    text_log_buffer           : Ada.Strings.Unbounded.Unbounded_String;
    text_log_label     : Guiyom.Widget.Label.Label_Access := null;
    text_log_scroll    : Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access := null;

    text_editor              : Guiyom.Widget.Text_Editor.Text_Editor_Access := null;

    progress_bar   : Guiyom.Widget.Progress_Bar.Progress_Bar_Access := null;
    progress_label : Guiyom.Widget.Label.Label_Access := null;

    demo_stack        : Guiyom.Widget.Layout.Stack.Stack_Access := null;
    demo_stack_first  : Guiyom.Widget.Widget_Access := null;
    demo_stack_second : Guiyom.Widget.Widget_Access := null;

    tab_view             : Guiyom.Widget.Tab_View.Tab_View_Access := null;
    tab_status_label     : Guiyom.Widget.Label.Label_Access := null;
    dnd_status_label     : Guiyom.Widget.Label.Label_Access := null;
    tab_dynamic_present  : Boolean := False;
    tab_long_title       : Boolean := False;

    theme_size_samples : Semantic_Label_Array := [others => null];
    theme_size_sample  : Guiyom.Widget.Label.Label_Access := null;
    theme_size_status  : Guiyom.Widget.Label.Label_Access := null;

    menu_status_label        : Guiyom.Widget.Label.Label_Access := null;
    file_dialog_status_label : Guiyom.Widget.Label.Label_Access := null;
    file_dialog_activity     : Manual_Dialog_Activity;
    framework_status_label   : Guiyom.Widget.Label.Label_Access := null;
    action_status_label    : Guiyom.Widget.Label.Label_Access := null;
    snapshot_status_label  : Guiyom.Widget.Label.Label_Access := null;
    tray_status_label      : Guiyom.Widget.Label.Label_Access := null;

    basic_click_count        : Natural := 0;
    image_button_click_count : Natural := 0;
    action_execution_count   : Natural := 0;
    framework_refresh_count  : Natural := 0;
    tray_activation_count    : Natural := 0;
    tray_menu_action_count   : Natural := 0;
  end record;

  app : aliased App_Context;

  type Reference_Basic_Mode is (Raw_Basic, Idiomatic_Basic);
  procedure build_reference_basic (mode : Reference_Basic_Mode);
  procedure build_reference_dense (mode : Reference_Basic_Mode);

  procedure build_window;

end Guiyom_Demo;

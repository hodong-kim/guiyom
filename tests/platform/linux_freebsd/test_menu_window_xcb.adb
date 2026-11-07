-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- Opt-in native XTEST supervisor probe; never starts on a default desktop.
with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Real_Time;
with Ada.Text_IO;
with Guiyom;
with Guiyom.Actions;
with Guiyom.Fonts;
with Guiyom.Theme;
with Guiyom.Display;
with Guiyom.Display.XCB;
with Guiyom.Display.XCB.Tester;
with Guiyom.Menus;
with Guiyom.Session;
with Guiyom.Session.Tester;
with Guiyom.Session.X11_Anchors;
with Guiyom.Session.XCB_Runtime_Fixture;
with Guiyom.Widget;
with Guiyom.Widget.Menu_View;
with Guiyom.Widget.Scroll;
with Guiyom.Widget.Scroll_Viewport;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with Guiyom.Widget.Window.Presentation;
with Guiyom.Window_Control;
with Interfaces;
with System;
with System.Storage_Elements;

procedure Test_Menu_Window_XCB is
  use type Ada.Real_Time.Time;
  use type Guiyom.Anchor_Import_Status;
  use type Guiyom.Coord;
  use type Guiyom.Rect;
  use type Interfaces.Integer_64;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Window_Control.Control_Revision;

  session : aliased Guiyom.Session.Context;
  initialized : Boolean := False;
  window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
  model : Guiyom.Menus.Menu_Model_Access := Guiyom.Menus.create;
  action : Guiyom.Actions.Action_Access := null;
  child_model : Guiyom.Menus.Menu_Model_Access := null;
  hierarchical, measured, scrolling, compact : Boolean := False;
  row_count : Positive := 2;
  glyphs, glyph_reference : Boolean := False;
  glyph_scale : Positive := 2;
  reference_width : Guiyom.Extent := 500;
  glyph_label : constant String := "Ágjpqy é 한글 日本語";
  child_view, opening_row : Guiyom.Widget.Widget_Access := null;
  display : access Guiyom.Display.Context'class := null;
  root, view, column : Guiyom.Widget.Widget_Access := null;
  area, viewport, back : Guiyom.Widget.Widget_Access := null;
  rows : array (1 .. 2) of Guiyom.Widget.Widget_Access := [others => null];
  count : Natural := 0;
  counts : array (1 .. 32) of Natural := [others => 0];
  selected : Natural := 0;
  reopen : Boolean := False;
  hidden_before_action : Boolean := False;

  procedure require (condition : Boolean; message : String) is
  begin
    if not condition then raise Program_Error with message; end if;
  end require;

  procedure say (message : String) is
  begin
    Ada.Text_IO.Put_Line (message);
    Ada.Text_IO.Flush;
  end say;

  procedure wait_for (expected : String) is
    line : constant String := Ada.Text_IO.Get_Line;
  begin
    require (line = expected, "Unexpected supervisor phase");
  end wait_for;

  procedure activate (data : System.Address) is
  begin
    count := count + 1;
    selected := Natural (System.Storage_Elements.To_Integer (data));
    counts(selected) := counts(selected) + 1;
    hidden_before_action := not window.is_visible;
    if reopen then window.set_visible (True); end if;
  end activate;

  procedure pump_until_action (expected : Natural) is
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.Seconds (5);
  begin
    while count < expected and then Ada.Real_Time.Clock < deadline loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      delay 0.001;
    end loop;
    require (count = expected, "Native pointer Action count mismatch count=" & Natural'Image(count) &
      " chain=" & Natural'Image(Guiyom.Widget.Window.Tester.popup_chain_depth_for_test(window)) &
      " layout=" & Boolean'Image(Guiyom.Widget.Window.Tester.is_layout_pending(window)) &
      " visible=" & Boolean'Image(window.is_visible));
  end pump_until_action;

  function row_visible (index : Positive) return Boolean;
  procedure report_scroll_geometry (index : Positive);
  function row_intersection (index : Positive) return Guiyom.Rect;

  procedure ready (selected_index : Natural := 0) is
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.Seconds (5);
    pending : Boolean := True;
    revision : Guiyom.Window_Control.Control_Revision := 0;
    geometry : Guiyom.Rect;
    current : Guiyom.Window_Control.Control_Revision := 0;
    call : Guiyom.Widget.Window.Tester.Active_Call;
  begin
    loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      Guiyom.Display.XCB.Tester.capture_anchor_input_for_test
        (Guiyom.Display.XCB.Context(display.all), window.get_handle, pending, revision);
      geometry := rows(2).get_geometry;
      declare
        acquired : Boolean := False;
      begin
        Guiyom.Widget.Window.Tester.acquire_call_for_test (window, call);
        acquired := True;
        current := Guiyom.Widget.Window.Tester.capture_visible_revision_for_test (call, view);
        acquired := False;
        Guiyom.Widget.Window.Tester.release_call_for_test (call);
      exception
        when failure : others =>
          declare primary : Ada.Exceptions.Exception_Occurrence; begin
            Ada.Exceptions.Save_Occurrence (primary, failure);
            if acquired then
              begin Guiyom.Widget.Window.Tester.release_call_for_test (call);
              exception when others => null; end;
            end if;
            Ada.Exceptions.Reraise_Occurrence (primary);
          end;
      end;
      exit when not pending and then revision /= 0 and then revision = current and then
        not Guiyom.Widget.Window.Tester.is_layout_pending (window) and then
        geometry.width > 0 and then geometry.height > 0 and then
        (selected_index = 0 or else
          (rows(selected_index).is_focused and then
            (if compact then row_intersection(selected_index).width > 0 and then
              row_intersection(selected_index).height > 0 else row_visible(selected_index))));
      if Ada.Real_Time.Clock >= deadline then
        say("READINESS_TIMEOUT pending=" & Boolean'Image(pending) &
          " input=" & Guiyom.Window_Control.Control_Revision'Image(revision) &
          " visible=" & Guiyom.Window_Control.Control_Revision'Image(current) &
          " layout=" & Boolean'Image(
            Guiyom.Widget.Window.Tester.is_layout_pending(window)));
        if selected_index /= 0 and then scrolling then
          report_scroll_geometry(selected_index);
        end if;
        raise Program_Error with "Menu native input/layout/reveal readiness timeout";
      end if;
      delay 0.001;
    end loop;
  end ready;

  procedure publish_controls is
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.Seconds (5);
  begin
    loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      exit when not Guiyom.Session.Tester.control_publication_is_pending_for_test (session);
      require (Ada.Real_Time.Clock < deadline, "Control publication timeout");
      delay 0.001;
    end loop;
  end publish_controls;

  procedure report_rows is
    x, y : Guiyom.Coord;
    geometry : Guiyom.Rect;
    function physical (value : Guiyom.Coord) return Integer is
      (Guiyom.Display.XCB.Tester.creation_physical_pixel_for_test
        (Guiyom.Display.XCB.Context(display.all), Integer(value)));
  begin
    for i in rows'Range loop
      rows(i).get_absolute_position (x, y);
      geometry := rows(i).get_geometry;
      if compact then
        geometry := row_intersection(i);
        x := geometry.x; y := geometry.y;
      end if;
      say ("ROW" & Integer'Image(i) &
        Integer'Image(physical(x)) & Integer'Image(physical(y)) &
        Integer'Image(physical(geometry.width)) & Integer'Image(physical(geometry.height)));
    end loop;
    geometry := root.get_geometry;
    say ("CLIENT" & Integer'Image(physical(geometry.width)) &
      Integer'Image(physical(geometry.height)));
  end report_rows;

  procedure drop (value : in out Guiyom.Widget.Widget_Access) is
    held : constant Guiyom.Widget.Widget_Access := value;
  begin
    value := null;
    if held /= null then Guiyom.Widget.release_live (held); end if;
  end drop;

  procedure load_root_rows is
  begin
    for row of rows loop drop (row); end loop;
    drop (column);
    drop (child_view); drop (viewport); drop (area); drop(back);
    column := Guiyom.Widget.Tester.retain_child_for_test (view.all, 1);
    if scrolling then
      area := column; column := null;
      viewport := Guiyom.Widget.Tester.retain_child_for_test(area.all, 1);
      column := Guiyom.Widget.Tester.retain_child_for_test(viewport.all, 1);
    end if;
    for i in rows'Range loop
      rows(i) := Guiyom.Widget.Tester.retain_child_for_test
        (column.all, (if scrolling and then not compact and then i = 2 then row_count else i));
    end loop;
  end load_root_rows;

  function row_intersection (index : Positive) return Guiyom.Rect is
    x, y, vx, vy, right, bottom : Guiyom.Coord;
    r, v : Guiyom.Rect;
  begin
    rows(index).get_absolute_position(x, y);
    viewport.get_absolute_position(vx, vy);
    r := rows(index).get_geometry; v := viewport.get_geometry;
    right := Guiyom.Coord'min(x + r.width, vx + v.width);
    bottom := Guiyom.Coord'min(y + r.height, vy + v.height);
    x := Guiyom.Coord'max(x, vx); y := Guiyom.Coord'max(y, vy);
    return (x, y, Guiyom.Coord'max(0, right-x), Guiyom.Coord'max(0, bottom-y));
  end row_intersection;

  function row_visible (index : Positive) return Boolean is
    x, y, vx, vy : Guiyom.Coord;
    row_geometry, viewport_geometry : Guiyom.Rect;
    bounds : constant Guiyom.Widget.Widget_Access :=
      (if scrolling then viewport else view);
  begin
    rows(index).get_absolute_position(x, y);
    bounds.get_absolute_position(vx, vy);
    row_geometry := rows(index).get_geometry;
    viewport_geometry := bounds.get_geometry;
    return x >= vx and then y >= vy and then
      x + row_geometry.width <= vx + viewport_geometry.width and then
      y + row_geometry.height <= vy + viewport_geometry.height;
  end row_visible;

  procedure report_scroll_geometry (index : Positive) is
    x, y, vx, vy : Guiyom.Coord;
    row_geometry, viewport_geometry : Guiyom.Rect;
    bounds : constant Guiyom.Widget.Widget_Access :=
      (if scrolling then viewport else view);
    vertical : constant Guiyom.Widget.Scroll.Context_Access :=
      Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).
        get_vertical_scroll_context;
    horizontal : constant Guiyom.Widget.Scroll.Context_Access :=
      Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).
        get_horizontal_scroll_context;
  begin
    rows(index).get_absolute_position(x, y);
    bounds.get_absolute_position(vx, vy);
    row_geometry := rows(index).get_geometry;
    viewport_geometry := bounds.get_geometry;
    say("SCROLL_GEOMETRY row=" & Positive'Image(index) &
      " focused=" & Boolean'Image(rows(index).is_focused) &
      " xy=" & Guiyom.Coord'Image(x) & Guiyom.Coord'Image(y) &
      " size=" & Guiyom.Extent'Image(row_geometry.width) &
        Guiyom.Extent'Image(row_geometry.height) &
      " viewport=" & Guiyom.Coord'Image(vx) & Guiyom.Coord'Image(vy) &
        Guiyom.Extent'Image(viewport_geometry.width) &
        Guiyom.Extent'Image(viewport_geometry.height) &
      " offsets=" & Guiyom.Extent'Image(
        Guiyom.Widget.Scroll.get_offset(horizontal.all)) &
        Guiyom.Extent'Image(Guiyom.Widget.Scroll.get_offset(vertical.all)));
  end report_scroll_geometry;

  procedure require_row_visible (index : Positive) is
  begin
    require(row_visible(index),
      "Selected native row is not wholly inside its viewport");
  end require_row_visible;

  procedure page_vertical_round_trip is
    vertical : constant Guiyom.Widget.Scroll.Context_Access :=
      Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).
        get_vertical_scroll_context;
    horizontal : constant Guiyom.Widget.Scroll.Context_Access :=
      Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).
        get_horizontal_scroll_context;
    initial_geometry : constant Guiyom.Rect := column.get_geometry;
    page_extent : constant Guiyom.Coord :=
      Guiyom.Widget.Scroll.get_viewport_extent(vertical.all);
    down_offset : constant Guiyom.Coord := Guiyom.Coord'min
      (page_extent, Guiyom.Widget.Scroll.get_max_offset(vertical.all));

    procedure settle_projection (expected : Guiyom.Coord) is
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5);
      geometry : Guiyom.Rect;
    begin
      loop
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
        geometry := column.get_geometry;
        exit when not Guiyom.Widget.Window.Tester.is_layout_pending(window) and then
          geometry.x = initial_geometry.x and then
          geometry.y = initial_geometry.y - expected;
        if Ada.Real_Time.Clock >= deadline then
          declare
            native_pending : Boolean;
            input_revision : Guiyom.Window_Control.Control_Revision;
          begin
            Guiyom.Display.XCB.Tester.capture_anchor_input_for_test
              (Guiyom.Display.XCB.Context(display.all), window.get_handle,
               native_pending, input_revision);
            say("PAGE_TIMEOUT expected=" & Guiyom.Coord'Image(expected) &
              " actual=" & Guiyom.Coord'Image(
                Guiyom.Widget.Scroll.get_offset(vertical.all)) &
              " page=" & Guiyom.Coord'Image(page_extent) &
              " initial_xy=" & Guiyom.Coord'Image(initial_geometry.x) &
                Guiyom.Coord'Image(initial_geometry.y) &
              " current_xy=" & Guiyom.Coord'Image(geometry.x) &
                Guiyom.Coord'Image(geometry.y) &
              " layout_pending=" & Boolean'Image(
                Guiyom.Widget.Window.Tester.is_layout_pending(window)) &
              " native_pending=" & Boolean'Image(native_pending) &
              " input_revision=" &
                Guiyom.Window_Control.Control_Revision'Image(input_revision) &
              " control_revision=" & Guiyom.Window_Control.Control_Revision'Image(
                Guiyom.Widget.Window.Tester.control_revision_for_test(window)) &
              " first_focused=" & Boolean'Image(rows(1).is_focused) &
              " last_focused=" & Boolean'Image(rows(2).is_focused) &
              " actions=" & Natural'Image(count));
            report_scroll_geometry(1);
          end;
          raise Program_Error with
            "Native page offset did not settle into content projection";
        end if;
        delay 0.001;
      end loop;
      -- A paged-away selected row is intentional: do not request reveal here.
      ready;
      require(Guiyom.Widget.Scroll.get_offset(vertical.all) = expected and then
        column.get_geometry.y = initial_geometry.y - expected,
        "Native page command snapped back or lost its settled projection");
      require(rows(1).is_focused and then not rows(2).is_focused and then count = 0,
        "Native page command changed focus or executed an Action");
    end settle_projection;
  begin
    require(Guiyom.Widget.Scroll.get_offset(vertical.all) = 0 and then
      Guiyom.Widget.Scroll.get_max_offset(horizontal.all) = 0 and then
      page_extent > 0 and then down_offset > 0 and then rows(1).is_focused,
      "Native page fixture requires a focused first row and vertical overflow only");
    require(not Guiyom.Widget.Menu_View.navigate(window,
      Guiyom.Widget.Menu_View.Scroll_Page_Right) and then
      not Guiyom.Widget.Menu_View.navigate(window,
        Guiyom.Widget.Menu_View.Scroll_Page_Left),
      "Non-overflow horizontal native page command must reject movement");
    require(Guiyom.Widget.Menu_View.navigate(window,
      Guiyom.Widget.Menu_View.Scroll_Page_Down),
      "Native caller Page Down was rejected");
    require(Guiyom.Widget.Scroll.get_offset(vertical.all) = down_offset,
      "Native Page Down did not accept one viewport extent");
    settle_projection(down_offset);
    say("PAGE_DOWN_SETTLED" & Guiyom.Coord'Image(down_offset));
    require(Guiyom.Widget.Menu_View.navigate(window,
      Guiyom.Widget.Menu_View.Scroll_Page_Up),
      "Native caller Page Up was rejected");
    settle_projection(0);
    ready(selected_index => 1);
    require_row_visible(1);
    say("PAGE_UP_SETTLED 0");
  end page_vertical_round_trip;

  procedure wheel_then_last is
    deadline : Ada.Real_Time.Time;
    vertical : constant Guiyom.Widget.Scroll.Context_Access :=
      Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).
        get_vertical_scroll_context;
    initial : constant Guiyom.Widget.Scroll.Snapshot :=
      Guiyom.Widget.Scroll.get_snapshot(vertical.all);
    initial_geometry : constant Guiyom.Rect := column.get_geometry;
    native_wheel_notches : constant := 3;
    expected_offset : Guiyom.Coord;
  begin
    -- Runner injects exactly three button-5 presses. XCB maps each press to
    -- one Scroll_Lines +1; releases do not scroll. Await that entire batch.
    require(initial.line_step > 0 and then
      initial.line_step <= Guiyom.Coord'Last / native_wheel_notches and then
      Guiyom.Widget.Scroll.get_max_offset(vertical.all) - initial.offset >=
        native_wheel_notches * initial.line_step,
      "Native wheel batch requires an unclamped three-line range");
    expected_offset := initial.offset + native_wheel_notches * initial.line_step;
    wait_for("WHEEL_DOWN");
    deadline := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5);
    loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
      exit when Guiyom.Widget.Scroll.get_offset(vertical.all) = expected_offset and then
        column.get_geometry.y =
          initial_geometry.y - (expected_offset - initial.offset) and then
        not Guiyom.Widget.Window.Tester.is_layout_pending(window);
      require(Ada.Real_Time.Clock < deadline, "Native wheel batch did not settle all three presses");
      delay 0.001;
    end loop;
    ready;
    require(count = 0 and then
      Guiyom.Widget.Scroll.get_offset(vertical.all) = expected_offset and then
      column.get_geometry.y =
        initial_geometry.y - (expected_offset - initial.offset),
      "Native wheel selected an Action or snapped back to unchanged focus");
    say("SCROLL_OFFSET" & Guiyom.Extent'Image(Guiyom.Widget.Scroll.get_offset(vertical.all)));
    say("WHEEL_READY");
    wait_for("NAVIGATE_LAST");
    require(Guiyom.Widget.Menu_View.navigate(window, Guiyom.Widget.Menu_View.Last_Item),
      "Caller Last navigation rejected");
    ready(selected_index => 2);
    require(rows(2).is_focused, "Last item did not receive logical focus");
    require_row_visible(2);
    report_rows;
    say("LAST_READY");
  end wheel_then_last;

  procedure open_child is
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.Seconds (5);
    publication : Guiyom.Widget.Window.Presentation.Popup_Publication_State;
  begin
    loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      exit when Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (window) = 1 and then
        not Guiyom.Widget.Window.Tester.is_layout_pending (window);
      require (Ada.Real_Time.Clock < deadline, "Native submenu open timeout");
      delay 0.001;
    end loop;
    require (count = 0 or else count = 1, "Opening submenu executed an Action");
    Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
      (window, opening_row, child_view, publication);
    require (child_view /= null and then publication.is_current_owner,
      "Physical submenu lost exact opening row");
    if compact then
      require(child_view.get_geometry = view.get_geometry,
        "Compact child does not replace the same pane rectangle");
      child_view.set_border_policy
        ((Guiyom.Widget.Border_Visible, (Guiyom.Widget.Explicit_Border, 3),
          (Guiyom.Widget.Explicit_Border, (0, 255, 1, 255))));
    else
      require (child_view.get_geometry.x >= view.get_geometry.width,
        "Physical submenu overlaps its parent pane");
    end if;
    for row of rows loop drop (row); end loop;
    drop (column);
    drop(viewport); drop(area); drop(back);
    column := Guiyom.Widget.Tester.retain_child_for_test (child_view.all, 1);
    if compact then
      area := column; column := null;
      viewport := Guiyom.Widget.Tester.retain_child_for_test(area.all, 1);
      column := Guiyom.Widget.Tester.retain_child_for_test(viewport.all, 1);
      back := Guiyom.Widget.Tester.retain_child_for_test(child_view.all, 2);
    end if;
    for i in rows'Range loop
      rows(i) := Guiyom.Widget.Tester.retain_child_for_test
        (column.all, (if compact and then i = 2 then row_count else i));
    end loop;
    ready;
    report_rows;
  end open_child;

  procedure cleanup is
  begin
    for row of rows loop drop (row); end loop;
    drop (column); drop (viewport); drop (area); drop(back);
    drop (child_view); drop (opening_row); drop (view); drop (root);
    if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
    Guiyom.Menus.destroy (model);
    Guiyom.Menus.destroy (child_model);
    Guiyom.Actions.release (action);
    if initialized then
      initialized := False;
      Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
    end if;
  end cleanup;

  procedure wait_for_glyph (expected : String) is
  begin
    loop
      declare
        line : constant String := Ada.Text_IO.Get_Line;
      begin
        exit when line = expected;
        require(line = "GLYPH_PUMP", "Unexpected glyph supervisor phase");
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
        say("GLYPH_PUMPED");
      end;
    end loop;
  end wait_for_glyph;


  procedure wait_for_compact (expected : String) is
  begin
    loop
      declare line : constant String := Ada.Text_IO.Get_Line; begin
        exit when line = expected;
        require(line = "COMPACT_PUMP", "Unexpected compact supervisor phase");
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
        say("COMPACT_PUMPED");
      end;
    end loop;
  end wait_for_compact;

  procedure report_compact_chrome is
    x, y : Guiyom.Coord;
    r : Guiyom.Rect;
    function physical(value : Guiyom.Coord) return Integer is
      (Guiyom.Display.XCB.Tester.creation_physical_pixel_for_test
        (Guiyom.Display.XCB.Context(display.all), Integer(value)));
  begin
    if back /= null then
      back.get_absolute_position(x,y); r := back.get_geometry;
      say("ROW 3" & Integer'Image(physical(x)) & Integer'Image(physical(y)) &
        Integer'Image(physical(r.width)) & Integer'Image(physical(r.height)));
      viewport.get_absolute_position(x,y); r := viewport.get_geometry;
      say("VIEWPORT" & Integer'Image(physical(x)) & Integer'Image(physical(y)) &
        Integer'Image(physical(r.width)) & Integer'Image(physical(r.height)));
      require(back.get_geometry.y + back.get_geometry.height <=
        area.get_geometry.y or else area.get_geometry.y +
        area.get_geometry.height <= back.get_geometry.y,
        "Back chrome overlaps scrollable Area");
    end if;
  end report_compact_chrome;

  procedure compact_child_first is
  begin
    open_child;
    require(Guiyom.Widget.Menu_View.navigate(window, Guiyom.Widget.Menu_View.First_Item),
      "Compact First rejected");
    ready(selected_index => 1);
    report_rows; report_compact_chrome;
  end compact_child_first;

  procedure compact_pages is
    h : constant Guiyom.Widget.Scroll.Context_Access :=
      Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).get_horizontal_scroll_context;
    v : constant Guiyom.Widget.Scroll.Context_Access :=
      Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).get_vertical_scroll_context;
    original : constant Guiyom.Rect := column.get_geometry;
    chrome : constant Guiyom.Rect := back.get_geometry;
    hx : Guiyom.Coord := 0;
    vy : Guiyom.Coord := 0;
    commands : constant array(1..4) of Guiyom.Widget.Menu_View.Navigation_Command :=
      [Guiyom.Widget.Menu_View.Scroll_Page_Right, Guiyom.Widget.Menu_View.Scroll_Page_Left,
       Guiyom.Widget.Menu_View.Scroll_Page_Down, Guiyom.Widget.Menu_View.Scroll_Page_Up];
  begin
    require(Guiyom.Widget.Scroll.get_offset(h.all)=0 and then
      Guiyom.Widget.Scroll.get_offset(v.all)=0 and then
      Guiyom.Widget.Scroll.get_max_offset(h.all)>0 and then
      Guiyom.Widget.Scroll.get_max_offset(v.all)>0,
      "Compact fixture requires both-axis overflow at origin");
    for i in commands'Range loop
      if i=1 then hx := Guiyom.Coord'min(Guiyom.Widget.Scroll.get_viewport_extent(h.all),
        Guiyom.Widget.Scroll.get_max_offset(h.all));
      elsif i=2 then hx:=0;
      elsif i=3 then vy:=Guiyom.Coord'min(Guiyom.Widget.Scroll.get_viewport_extent(v.all),
        Guiyom.Widget.Scroll.get_max_offset(v.all));
      else vy:=0; end if;
      require(Guiyom.Widget.Menu_View.navigate(window, commands(i)), "Compact page rejected");
      declare deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5);
      begin
        loop
          Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
          exit when not Guiyom.Widget.Window.Tester.is_layout_pending(window) and then
            column.get_geometry.x=original.x-hx and then column.get_geometry.y=original.y-vy;
          require(Ada.Real_Time.Clock<deadline,"Compact page projection timeout");
          delay 0.001;
        end loop;
      end;
      ready;
      require(Guiyom.Widget.Scroll.get_offset(h.all)=hx and then
        Guiyom.Widget.Scroll.get_offset(v.all)=vy and then
        back.get_geometry=chrome and then rows(1).is_focused and then count=0,
        "Compact page changed Back/focus/Action or snapped back");
      report_compact_chrome;
      say("COMPACT_PAGE" & Positive'Image(i));
      wait_for_compact("NEXT_PAGE");
    end loop;
  end compact_pages;

  procedure compact_round_trip is
  begin
    wait_for_compact("OPEN_COMPACT");
    compact_child_first; say("COMPACT_CHILD");
    wait_for_compact("BACK");
    declare deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.Seconds(5);
    begin
      loop
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
        exit when Guiyom.Widget.Window.Tester.popup_chain_depth_for_test(window)=0 and then
          not Guiyom.Widget.Window.Tester.is_layout_pending(window);
        require(Ada.Real_Time.Clock<deadline, "Physical compact Back timeout");
        delay 0.001;
      end loop;
    end;
    load_root_rows; ready; report_rows;
    require(count=0 and then window.is_visible,"Back selected Action or hid root");
    say("COMPACT_ROOT");
    wait_for_compact("OPEN_COMPACT");
    compact_child_first; say("COMPACT_CHILD");
    wait_for_compact("PAGES");
    compact_pages;
    require(Guiyom.Widget.Menu_View.navigate(window,Guiyom.Widget.Menu_View.Last_Item),
      "Compact Last rejected");
    ready(selected_index=>2); report_rows; report_compact_chrome;
    say("LAST_READY");
  end compact_round_trip;

  procedure report_glyph_style (index : Positive) is
    definition : constant Guiyom.Theme.Definition := rows(index).get_theme;
  begin
    say("GLYPH_STYLE row=" & Positive'Image(index) &
      " focused=" & Boolean'Image(rows(index).is_focused) &
      " focus_visible=" & Boolean'Image(rows(index).is_focus_visible) &
      " style=" & Guiyom.Fonts.Style'Image(definition.typography.default_font.style) &
      " ring=" & Interfaces.Unsigned_8'Image(definition.palette.focus_ring.red) &
        Interfaces.Unsigned_8'Image(definition.palette.focus_ring.green) &
        Interfaces.Unsigned_8'Image(definition.palette.focus_ring.blue));
    if scrolling then report_scroll_geometry(index); end if;
  end report_glyph_style;

  procedure configure_glyph_scale is
    function byte (n : Natural) return Character is (Character'Val(n mod 256));
    function le32 (n : Natural) return String is
      (byte(n) & byte(n / 256) & byte(n / 65536) & byte(n / 16777216));
    function setting (name : String; value : Natural) return String is
      (Character'Val(0) & Character'Val(0) & byte(name'Length) &
       Character'Val(0) & name &
       String'(1 .. (4 - name'Length mod 4) mod 4 => Character'Val(0)) &
       le32(1) & le32(value));
    data : aliased constant String :=
      String'(1 .. 4 => Character'Val(0)) & le32(1) & le32(2) &
      setting("Gdk/WindowScalingFactor", glyph_scale) &
      setting("Gdk/UnscaledDPI", 96 * 1024);
    parsed : Boolean;
  begin
    Guiyom.Display.XCB.Tester.configure_initial_scale_from_xsettings_for_test
      (Guiyom.Display.XCB.Context(display.all), data'Address, data'Length, parsed);
    require(parsed, "Glyph fixture XSettings scales rejected");
  end configure_glyph_scale;

  procedure set_glyph_theme is
    definition : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
  begin
    definition.typography.default_font.style := Guiyom.Fonts.Italic;
    -- Uniform white adjacent chrome makes the full guard-band comparable.
    definition.palette.background := Guiyom.COLOR_WHITE;
    definition.palette.view_background := Guiyom.COLOR_WHITE;
    definition.palette.surface := Guiyom.COLOR_WHITE;
    definition.palette.border := Guiyom.COLOR_WHITE;
    definition.palette.divider := Guiyom.COLOR_WHITE;
    definition.palette.control_bg := [others => Guiyom.COLOR_WHITE];
    definition.palette.control_fg := [others => Guiyom.COLOR_WHITE];
    definition.palette.scroll_bar_track := [others => Guiyom.COLOR_WHITE];
    definition.palette.scroll_bar_thumb := [others => Guiyom.COLOR_WHITE];
    definition.palette.item_bg := [others => Guiyom.COLOR_WHITE];
    definition.palette.item_fg := [others => Guiyom.COLOR_BLACK];
    definition.palette.focus_ring := (255, 0, 255, 255);
    window.set_theme(definition);
  end set_glyph_theme;

begin
  require (Ada.Command_Line.Argument_Count in 2 .. 4 and then
    Ada.Command_Line.Argument(1) = "--isolated-xvfb",
    "Private Xvfb supervisor arguments required");
  if Ada.Command_Line.Argument_Count >= 3 then
    require (Ada.Command_Line.Argument(3) in "--hierarchy" | "--measured" | "--scroll" | "--compact" | "--compact-2" |
      "--glyph-scroll-1" | "--glyph-scroll-2" |
      "--glyph-reference-1" | "--glyph-reference-2", "Unknown probe mode");
    hierarchical := Ada.Command_Line.Argument(3) = "--hierarchy";
    compact := Ada.Command_Line.Argument(3) in "--compact" | "--compact-2";
    if compact then
      glyph_scale := (if Ada.Command_Line.Argument(3)="--compact-2" then 2 else 1);
    end if;
    measured := Ada.Command_Line.Argument(3) = "--measured";
    glyphs := Ada.Command_Line.Argument(3) in
      "--glyph-scroll-1" | "--glyph-scroll-2" |
      "--glyph-reference-1" | "--glyph-reference-2";
    glyph_reference := Ada.Command_Line.Argument(3) in
      "--glyph-reference-1" | "--glyph-reference-2";
    if glyphs then
      glyph_scale := (if Ada.Command_Line.Argument(3) in
        "--glyph-scroll-1" | "--glyph-reference-1" then 1 else 2);
    end if;
    scrolling := compact or else Ada.Command_Line.Argument(3) = "--scroll" or else
      (glyphs and then not glyph_reference);
    require((Ada.Command_Line.Argument_Count = 4) = glyph_reference,
      "Reference extent required only for glyph reference");
    if glyph_reference then
      reference_width := Guiyom.Extent'Value(Ada.Command_Line.Argument(4));
      require(reference_width in 20 .. 600, "Reference width exceeds bound");
    end if;
    if scrolling then row_count := 32; end if;
    if hierarchical or else compact then child_model := Guiyom.Menus.create; end if;
  end if;
  Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
  initialized := True;
  display := Guiyom.Session.Tester.get_display_for_test (session);
  require (display.all in Guiyom.Display.XCB.Context'Class, "XCB runtime required");
  if glyphs or else compact then configure_glyph_scale; end if;
  for i in 1 .. row_count loop
    action := Guiyom.Actions.create
      (name => "native-menu" & Integer'Image(i),
       callback => activate'Unrestricted_Access,
       user_data => System.Storage_Elements.To_Address
         (System.Storage_Elements.Integer_Address(i)));
    if hierarchical or else compact then
      Guiyom.Menus.append_item (child_model.all,
        (if compact then "Native" & Integer'Image(i) & " ABCDEFGHIJKLMNOPQRSTUVWXYZ" &
          " abcdefghijklmnopqrstuvwxyz 0123456789 ABCDEFGHIJKLMNOPQRSTUVWXYZ"
         else "Native item" & Integer'Image(i)), action);
    else
      Guiyom.Menus.append_item (model.all,
        (if glyphs then glyph_label else "Native item" & Integer'Image(i)), action);
    end if;
    action := null;
  end loop;
  if compact then
    Guiyom.Menus.append_submenu(model.all, "Open compact child", child_model);
    child_model := null;
    Guiyom.Menus.append_item(model.all, "Disabled root witness", null);
    window := Guiyom.Widget.Menu_View.create_measured_window
      (session'Unchecked_Access, model, (260,180), "Guiyom menu physical probe",
       overflow => Guiyom.Widget.Menu_View.Scroll_Overflow);
  elsif hierarchical then
    Guiyom.Menus.append_submenu (model.all, "Open child", child_model);
    child_model := null;
    Guiyom.Menus.append_item (model.all, "Disabled witness", null);
    window := Guiyom.Widget.Menu_View.create_window
      (session'Unchecked_Access, model, (500, 180),
       root_pane_extent => (180, 120), title => "Guiyom menu physical probe");
  elsif glyph_reference then
    window := Guiyom.Widget.Menu_View.create_window
      (session'Unchecked_Access, model, (reference_width, 120),
       "Guiyom menu physical probe");
  elsif scrolling then
    window := Guiyom.Widget.Menu_View.create_measured_window
      (session'Unchecked_Access, model,
       (if glyphs then (500, 160) else (260, 160)), "Guiyom menu physical probe",
       overflow => Guiyom.Widget.Menu_View.Scroll_Overflow);
    require(not window.is_visible and then not window.is_resizable,
      "Scrolling factory must return hidden fixed-size menu");
  elsif measured then
    window := Guiyom.Widget.Menu_View.create_measured_window
      (session'Unchecked_Access, model, (600, 300), "Guiyom menu physical probe");
    require(not window.is_visible and then not window.is_resizable,
      "Measured factory must return hidden fixed-size menu");
  else
    window := Guiyom.Widget.Menu_View.create_window
      (session'Unchecked_Access, model, (260, 120), "Guiyom menu physical probe");
  end if;
  if glyphs then set_glyph_theme; end if;
  Guiyom.Menus.destroy (model);
  root := Guiyom.Widget.Window.Tester.retain_widget_for_test (window);
  view := Guiyom.Widget.Tester.retain_child_for_test (root.all, 1);
  load_root_rows;
  if compact then
    view.set_border_policy
      ((Guiyom.Widget.Border_Visible, (Guiyom.Widget.Explicit_Border, 3),
        (Guiyom.Widget.Explicit_Border, (255, 0, 1, 255))));
  end if;
  if hierarchical or else compact then
    opening_row := Guiyom.Widget.Tester.retain_child_for_test (column.all, 1);
  end if;
  declare
    imported : constant Guiyom.Anchor_Import_Result :=
      Guiyom.Session.X11_Anchors.capture
        (session, Interfaces.Unsigned_32'Value(Ada.Command_Line.Argument(2)),
         (x => 148, y => 120, width => 2, height => 20));
  begin
    require (imported.status = Guiyom.Anchor_Available and then
      window.request_anchor (imported.anchor), "Qualified physical anchor rejected");
  end;
  window.set_visible (True);
  if hierarchical or else measured or else scrolling then
    -- Do not dispatch the Session observation/layout queue yet. Native creation
    -- and requested visibility alone must not map strict content.
    Guiyom.Session.Tester.publish_control_commands_for_test (session);
    say ("PRELAYOUT");
    wait_for ("LAYOUT");
  end if;
  ready;
  if scrolling or else glyphs then
    require(Guiyom.Widget.Menu_View.navigate(window, Guiyom.Widget.Menu_View.First_Item),
      "Initial caller First navigation rejected");
    ready(selected_index => 1);
    if not compact then require_row_visible(1); end if;
  end if;
  if scrolling and then not glyphs and then not compact then page_vertical_round_trip; end if;
  report_rows;
  say ("READY");
  if glyphs then
    declare
      scales : constant Guiyom.Scale_Set := window.get_scales;
      x, y : Guiyom.Coord;
    begin
      require(scales.display_scale.numerator = Interfaces.Integer_64(glyph_scale)
        and then scales.display_scale.denominator = 1
        and then scales.font_scale.numerator = Interfaces.Integer_64(glyph_scale)
        and then scales.font_scale.denominator = 1
        and then scales.text_scale_factor.numerator = 1
        and then scales.text_scale_factor.denominator = 1,
        "Glyph display/font scale mismatch");
      say("GLYPH_SCALE" & Positive'Image(glyph_scale));
      rows(1).get_absolute_position(x, y);
      require(x > 0 and then y > 0, "Glyph row guard margin missing");
      say("REFERENCE_WIDTH" & Guiyom.Extent'Image(
        rows(1).get_geometry.width + 2 * x));
    end;
    report_glyph_style(1);
    say("GLYPH_FIRST");
    wait_for_glyph("GLYPH_LAST");
    require(Guiyom.Widget.Menu_View.navigate(window, Guiyom.Widget.Menu_View.Last_Item),
      "Glyph Last navigation rejected");
    ready(selected_index => 2);
    require_row_visible(2);
    report_rows;
    report_glyph_style(2);
    say("GLYPH_LAST");
    wait_for_glyph("QUIT");
    require(count = 0, "Glyph sampling activated an Action");
    cleanup;
    say("DONE");
    return;
  end if;
  if compact then
    declare scales : constant Guiyom.Scale_Set := window.get_scales; begin
      require(scales.display_scale.numerator=Interfaces.Integer_64(glyph_scale) and then
        scales.display_scale.denominator=1 and then
        scales.font_scale.numerator=Interfaces.Integer_64(glyph_scale) and then
        scales.font_scale.denominator=1 and then
        scales.text_scale_factor.numerator=1 and then
        scales.text_scale_factor.denominator=1, "Compact actual scale mismatch");
      say("COMPACT_SCALE" & Positive'Image(glyph_scale));
    end;
    compact_round_trip;
  elsif scrolling then wheel_then_last; end if;
  if hierarchical then
    wait_for ("OPEN_CHILD");
    open_child;
    say ("CHILD_READY");
  end if;
  if compact then wait_for_compact("CLICK_SECOND");
  else wait_for ("CLICK_SECOND"); end if;
  pump_until_action (1);
  require (selected = row_count and then counts(1) = 0 and then counts(row_count) = 1 and then hidden_before_action and then not window.is_visible,
    "Second item must activate once after logical Hide");
  publish_controls;
  say ("FIRST_ACTION");
  wait_for ("REOPEN");
  reopen := True;
  if hierarchical or else compact then load_root_rows; end if;
  window.set_visible (True);
  ready;
  report_rows;
  say ("REOPEN_READY");
  if compact then
    wait_for_compact("OPEN_COMPACT");
    compact_child_first; say("FIRST_READY");
  elsif scrolling then
    wait_for("NAVIGATE_FIRST");
    say("BEFORE_FIRST");
    report_scroll_geometry(1);
    require(Guiyom.Widget.Menu_View.navigate(window, Guiyom.Widget.Menu_View.First_Item),
      "Caller First navigation rejected after reopen");
    say("AFTER_FIRST_ADMISSION");
    report_scroll_geometry(1);
    ready(selected_index => 1);
    say("AFTER_FIRST_SETTLEMENT");
    report_scroll_geometry(1);
    require(rows(1).is_focused, "First item did not receive logical focus");
    require_row_visible(1);
    report_rows;
    say("FIRST_READY");
  end if;
  if hierarchical then
    wait_for ("OPEN_CHILD");
    open_child;
    say ("REOPEN_CHILD_READY");
  end if;
  if compact then wait_for_compact("CLICK_FIRST");
  else wait_for ("CLICK_FIRST"); end if;
  pump_until_action (2);
  require (selected = 1 and then counts(1) = 1 and then counts(row_count) = 1 and then hidden_before_action and then window.is_visible,
    "First item callback must preserve its newer Show");
  if hierarchical or else compact then load_root_rows; end if;
  ready;
  say ("REOPEN_ACTION");
  wait_for ("DISMISS");
  require (Guiyom.Widget.Menu_View.navigate
    (window, Guiyom.Widget.Menu_View.Dismiss), "Dismiss rejected");
  publish_controls;
  require (not window.is_visible and then count = 2, "Dismiss invoked an Action");
  say ("DISMISSED");
  wait_for ("QUIT");
  cleanup;
  say ("DONE");
exception
  when failure : others =>
    Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
      Ada.Exceptions.Exception_Information (failure));
    begin cleanup; exception when others => null; end;
    Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end Test_Menu_Window_XCB;

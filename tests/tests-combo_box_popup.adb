-- ============================================================================
-- tests-combo_box_popup.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with GNAT.OS_Lib;
with Ada.Text_IO;
with Ada.Exceptions;
with Guiyom.Theme.Guiyom;
with Guiyom.Widget.Label.Tester;
with Ada.Real_Time;
with Ada.Strings.Unbounded;
with Guiyom.Fonts;
with Guiyom.Render_Commands;
with Interfaces;
with Guiyom.Text_Layout;
with Ada.Unchecked_Deallocation;
with Clair.Status;
with Guiyom.Session_Internals;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Events;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Session.Tester;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.Combo_Box;
with Guiyom.Widget.Combo_Box.Tester;
with Guiyom.Widget.List_View;
with Guiyom.Widget.Label;
with Guiyom.Widget.Scroll;
with Guiyom.Theme;
with Guiyom.Text_Layout.Reference_Provider;
with Guiyom.Text_Layout_Provider;
with Guiyom.Text_Layout_Factory;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Presentation;
with Guiyom.Widget.Window.Tester;
with Guiyom.Widget.Tester;
with Clair.Test.Assertions;

package body Tests.Combo_Box_Popup is

  procedure stop_failed_scroll_fixture
    (primary, secondary : Ada.Exceptions.Exception_Occurrence) is
  begin
    begin
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
        Ada.Exceptions.Exception_Information(primary));
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
        Ada.Exceptions.Exception_Information(secondary));
    exception
      when others => null;
    end;
    GNAT.OS_Lib.OS_Exit (1);
  end stop_failed_scroll_fixture;

  use type Ada.Real_Time.Time;
  use type Clair.Status.Code;
  use type Guiyom.Session_Internals.Blocking_Work_Item_Access;
  use type Guiyom.Coord;
  use type Guiyom.Color_RGBA;
  use type Guiyom.Text_Layout.Layout_Access;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Widget.Button.Button_Access;
  use type Guiyom.Widget.Combo_Box.Combo_Box_Access;
  use type Guiyom.Widget.Window.Presentation.Overlay_Id;

  COMBO_X : constant Guiyom.Coord := 10;
  COMBO_Y : constant Guiyom.Coord := 10;
  COMBO_W : constant Guiyom.Coord := 160;
  COMBO_H : constant Guiyom.Coord := 32;

  type Combo_Layout is new Guiyom.Widget.Object with record
    combo : Guiyom.Widget.Widget_Access := null;
    rect : Guiyom.Rect := (COMBO_X, COMBO_Y, COMBO_W, COMBO_H);
  end record;
  type Combo_Layout_Access is access all Combo_Layout;
  overriding procedure on_arrange
    (self : in out Combo_Layout; allocated_rect : Guiyom.Rect);

  overriding procedure on_arrange
    (self : in out Combo_Layout; allocated_rect : Guiyom.Rect)
  is
    pragma Unreferenced (allocated_rect);
  begin
    if self.combo /= null then self.combo.arrange (self.rect); end if;
  end on_arrange;

  type Combo_Fixture is record
    session : aliased Guiyom.Session.Context;
    window  : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    combo   : Guiyom.Widget.Combo_Box.Combo_Box_Access := null;

    layout : Combo_Layout_Access := null;
    client : Guiyom.Size := (320, 480);
    session_initialized : Boolean := False;
    cleanup_completed   : Boolean := False;
  end record;


  type Activation_Observation is record
    callback_count : Natural := 0;
    active_refs : Natural := 0;
    selected_index : Natural := 0;
    expanded : Boolean := True;
  end record;

  type Activation_Callback_Combo is
    new Guiyom.Widget.Combo_Box.Object with record
      observation : access Activation_Observation := null;
      destroy_slot : access Guiyom.Widget.Combo_Box.Combo_Box_Access := null;
      reopen_on_change : Boolean := False;
      armed : Boolean := False;
    end record;

  type Activation_Callback_Combo_Access is
    access all Activation_Callback_Combo;

  overriding procedure on_selection_changed
    (self : in out Activation_Callback_Combo);

  overriding procedure on_selection_changed
    (self : in out Activation_Callback_Combo) is
  begin
    if not self.armed then
      return;
    end if;

    if self.observation /= null then
      self.observation.callback_count :=
        self.observation.callback_count + 1;
      self.observation.active_refs :=
        Guiyom.Widget.Tester.active_reference_count_for_test (self);
      self.observation.selected_index   := self.get_selected_index;
      self.observation.expanded         := self.is_expanded;
    end if;

    if self.reopen_on_change then
      Guiyom.Widget.Combo_Box.on_clicked (Guiyom.Widget.Combo_Box.Object(self));
    end if;

    if self.destroy_slot /= null then
      Guiyom.Widget.Combo_Box.destroy (self.destroy_slot.all);
    end if;
  end on_selection_changed;

  procedure dispatch_left_click
    (window : in out Guiyom.Widget.Window.Handle;
     x      : Guiyom.Coord;
     y      : Guiyom.Coord)
  is
    press : aliased Guiyom.Events.Event
          := (kind   => Guiyom.Events.Mouse_Button_Press,
              button => (x     => x,
                         y     => y,
                         which => Guiyom.Events.Left, others => <>),
              others => <>);
    release : aliased Guiyom.Events.Event
            := (kind   => Guiyom.Events.Mouse_Button_Release,
                button => (x     => x,
                           y     => y,
                           which => Guiyom.Events.Left, others => <>),
                others => <>);
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Mouse_Button_Press, press'access);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Mouse_Button_Release, release'access);
  end dispatch_left_click;

  procedure cleanup_fixture (fixture : in out Combo_Fixture) is
  begin
    if fixture.cleanup_completed then
      return;
    end if;

    fixture.cleanup_completed := True;

    if not fixture.window.is_null then
      Guiyom.Widget.Window.destroy (fixture.window);
    end if;

    if fixture.session_initialized then
      Guiyom.Session.Reference_Runtime_Fixture.finalize (fixture.session);
      fixture.session_initialized := False;
    end if;
  end cleanup_fixture;

  procedure setup_fixture (fixture : in out Combo_Fixture) is
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (fixture.session);
    fixture.session_initialized := True;

    fixture.window := Guiyom.Widget.Window.create
                        (context             => fixture.session'unchecked_access,
                         initial_client_size =>
                           (width  => Guiyom.Extent(320),
                            height => Guiyom.Extent(480)),
                         title               => "Combo Box Popup");

    -- This backend-neutral fixture receives no native ConfigureNotify.  Give
    -- the root its synthetic client geometry before measuring the overlay.
    Guiyom.Widget.Window.Tester.arrange_for_test
      (fixture.window, (x => 0, y => 0, width => 320, height => 480));

    if fixture.combo = null then
      fixture.combo := Guiyom.Widget.Combo_Box.create;
    end if;

    fixture.layout := new Combo_Layout;
    fixture.layout.combo := Guiyom.Widget.Widget_Access(fixture.combo);
    fixture.layout.add_child (Guiyom.Widget.Widget_Access(fixture.combo));
    fixture.window.add_child (Guiyom.Widget.Widget_Access(fixture.layout));
    fixture.layout.arrange ((0, 0, 320, 480));

    fixture.combo.arrange
      ((x      => COMBO_X,
        y      => COMBO_Y,
        width  => COMBO_W,
        height => COMBO_H));

    fixture.window.set_visible (True);
  end setup_fixture;

  procedure pump_popup (fixture : in out Combo_Fixture) is
  begin
    -- The reference Display supplies no native client observation. Resolve the
    -- explicit test allocation, then enter the real Window visual callback.
    -- That callback, never a detached test hook, owns preparation admission.
    if Guiyom.Widget.Window.Tester.is_layout_pending (fixture.window) then
      Guiyom.Widget.Window.Tester.resolve_pending_layout_for_test
        (fixture.window, fixture.client);
    end if;
    Guiyom.Widget.Window.Tester.dispatch_visual_for_test (fixture.window);
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test
      (fixture.session);
  end pump_popup;

  procedure await_popup_ready (fixture : in out Combo_Fixture) is
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (3.0);
  begin
    while fixture.combo.is_expanded loop
      pump_popup (fixture);
      exit when Guiyom.Widget.Combo_Box.Tester.popup_rows_ready_for_test
        (fixture.combo.all) and then
        not Guiyom.Widget.Window.Tester.is_layout_pending (fixture.window);
      if Ada.Real_Time.Clock >= deadline then
        raise Program_Error with "Combo popup did not become ready: rows=" &
          Boolean'Image(Guiyom.Widget.Combo_Box.Tester.popup_rows_ready_for_test (fixture.combo.all)) &
          " layout=" & Boolean'Image(Guiyom.Widget.Window.Tester.is_layout_pending (fixture.window)) &
          " work=" & Natural'Image(Guiyom.Session.Tester.blocking_work_outstanding_for_test (fixture.session));
      end if;
      -- Yield only; readiness is established by the observed state above.
      delay 0.001;
    end loop;
  end await_popup_ready;

  procedure open_popup (fixture : in out Combo_Fixture) is
  begin
    dispatch_left_click (fixture.window, COMBO_X + 8, COMBO_Y + (COMBO_H / 2));
    await_popup_ready (fixture);
  end open_popup;

  function popup_row_height (fixture : in out Combo_Fixture)
    return Guiyom.Coord
  is
    list : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Combo_Box.Tester.retain_popup_list_for_test (fixture.combo.all);
    height : Guiyom.Coord;
  begin
    if list = null then raise Program_Error with "Missing popup List"; end if;
    begin
      height := Guiyom.Widget.List_View.Object(list.all).get_item_height;
    exception
      when others =>
        begin Guiyom.Widget.release_live (list); exception when others => null; end;
        raise;
    end;
    Guiyom.Widget.release_live (list);
    return height;
  end popup_row_height;

  function expected_row_height
    (reporter : in out Clair.Test.Reporter.Context;
     fixture : in out Combo_Fixture; text : String) return Guiyom.Coord
  is
    label : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access
      (Guiyom.Widget.Label.create (text));
    result : Guiyom.Measure_Result;
    theme : constant Guiyom.Theme.Definition := fixture.combo.get_theme;
    popup : constant Guiyom.Rect :=
      Guiyom.Widget.Window.Tester.popup_geometry_for_test (fixture.window);
    width : constant Guiyom.Extent := Guiyom.Extent
      (Guiyom.Coord'max
        (0, (if fixture.combo.is_expanded then popup.width
             else Guiyom.Coord(fixture.client.width)) - 24));
  begin
    Clair.Test.Assertions.assert_true
      (reporter, fixture.combo.is_expanded and then
       popup.width <= Guiyom.Coord(fixture.client.width) and then
       popup.width >= Guiyom.Coord'min
         (fixture.layout.rect.width, Guiyom.Coord(fixture.client.width)),
       "Content measurement uses the committed bounded popup width.");
    fixture.layout.add_child (label);
    label.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.finite_limit (width)),
        vertical => (minimum => 0, maximum => Guiyom.unbounded_limit)));
    result := label.get_measure_result;
    Guiyom.Widget.destroy (label);
    return Guiyom.Coord(Guiyom.Extent'max
      (32, result.preferred.height + 2 * theme.metrics.control_padding_vertical));
  exception
    when others =>
      if label /= null then Guiyom.Widget.destroy (label); end if;
      raise;
  end expected_row_height;

  procedure check_popup_geometry
    (reporter : in out Clair.Test.Reporter.Context;
     fixture : in out Combo_Fixture; expected_height : Guiyom.Coord)
  is
    list : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Combo_Box.Tester.retain_popup_list_for_test (fixture.combo.all);
    row : Guiyom.Widget.Widget_Access := null;
    state : Guiyom.Widget.Scroll.Snapshot;
    popup : constant Guiyom.Rect :=
      Guiyom.Widget.Window.Tester.popup_geometry_for_test (fixture.window);
    count : constant Natural := fixture.combo.get_item_count;
  begin
    if list = null then raise Program_Error with "Missing actual popup List"; end if;
    state := Guiyom.Widget.List_View.Object(list.all).
      get_vertical_scroll_context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter, list.is_visible and then
       Guiyom.Widget.List_View.Object(list.all).get_item_height = expected_height,
       "Actual popup List uses the full-content uniform row height: expected=" &
         expected_height'Image & " actual=" &
         Guiyom.Widget.List_View.Object(list.all).get_item_height'Image &
         " visible=" & Boolean'Image(list.is_visible) &
         " popup_width=" & popup.width'Image &
         " list_width=" & list.get_geometry.width'Image);
    Clair.Test.Assertions.assert_true
      (reporter,
       popup.width <= Guiyom.Coord(fixture.client.width) and then
       popup.width >= Guiyom.Coord'min
         (fixture.layout.rect.width, Guiyom.Coord(fixture.client.width)) and then
       popup.height = Guiyom.Coord'min (200, expected_height * Guiyom.Coord(count)) and then
       list.get_geometry.height = popup.height and then
       state.viewport_extent = Guiyom.Extent(popup.height) and then
       state.content_extent = Guiyom.Extent(expected_height) * Guiyom.Extent(count) and then
       state.line_step = Guiyom.Extent(expected_height),
       "Popup, actual List viewport, full scroll extent and line step agree.");
    for index in 1 .. Guiyom.Widget.Tester.child_count_for_test (list.all) loop
      row := Guiyom.Widget.Tester.retain_child_for_test (list.all, index);
      if row.is_visible then
        Clair.Test.Assertions.assert_true
          (reporter, row.get_geometry.height = expected_height,
           "Every visible pooled popup row receives the uniform content height.");
      end if;
      Guiyom.Widget.release_live (row); row := null;
    end loop;
    Guiyom.Widget.release_live (list); list := null;
  exception
    when others =>
      if row /= null then Guiyom.Widget.release_live (row); end if;
      if list /= null then Guiyom.Widget.release_live (list); end if;
      raise;
  end check_popup_geometry;

  protected type Work_Gate is
    entry wait_release;
    procedure release_all;
  private
    released : Boolean := False;
  end Work_Gate;
  protected body Work_Gate is
    entry wait_release when released is begin null; end wait_release;
    procedure release_all is begin released := True; end release_all;
  end Work_Gate;

  type Gated_Work is new Guiyom.Session_Internals.Blocking_Work_Item with record
    gate : access Work_Gate;
  end record;
  overriding procedure run_blocking (self : in out Gated_Work) is
  begin
    self.gate.wait_release;
  end run_blocking;
  procedure free_work is new Ada.Unchecked_Deallocation
    (Guiyom.Session_Internals.Blocking_Work_Item'Class,
     Guiyom.Session_Internals.Blocking_Work_Item_Access);

  procedure occupy_workers
    (fixture : in out Combo_Fixture; gate : aliased in out Work_Gate;
     count : Positive := 2)
  is
    item : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
    accepted : Boolean;
    status : Clair.Status.Code;
  begin
    for index in 1 .. count loop
      item := new Gated_Work'(gate => gate'Unchecked_Access);
      status := Guiyom.Session.Widget_Bridge.submit_blocking_work
        (fixture.session, item, accepted);
      if status /= Clair.Status.OK or else not accepted or else item /= null then
        if item /= null then free_work (item); end if;
        raise Program_Error with "Cannot occupy Session work capacity";
      end if;
    end loop;
  exception
    when others =>
      if item /= null then free_work (item); end if;
      gate.release_all;
      raise;
  end occupy_workers;

  procedure await_work_idle (fixture : in out Combo_Fixture) is
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (3.0);
  begin
    loop
      pump_popup (fixture);
      exit when Guiyom.Session.Tester.blocking_work_is_idle_for_test (fixture.session);
      if Ada.Real_Time.Clock >= deadline then
        raise Program_Error with "Combo Session work did not settle";
      end if;
      delay 0.001;
    end loop;
  end await_work_idle;

  procedure add_standard_items (fixture : in out Combo_Fixture) is
  begin
    fixture.combo.add_item ("One");
    fixture.combo.add_item ("Two");
    fixture.combo.add_item ("Three");
  end add_standard_items;

  procedure add_many_items (fixture : in out Combo_Fixture) is
  begin
    fixture.combo.add_item ("One");
    fixture.combo.add_item ("Two");
    fixture.combo.add_item ("Three");
    fixture.combo.add_item ("Four");
    fixture.combo.add_item ("Five");
    fixture.combo.add_item ("Six");
    fixture.combo.add_item ("Seven");
    fixture.combo.add_item ("Eight");
    fixture.combo.add_item ("Nine");
    fixture.combo.add_item ("Ten");
  end add_many_items;

  procedure click_popup_item
    (fixture : in out Combo_Fixture;
     index   : Positive)
  is
    item_h : constant Guiyom.Coord := 32;
    item_x : constant Guiyom.Coord := COMBO_X + 8;
    item_y : constant Guiyom.Coord :=
      COMBO_Y + COMBO_H + (Guiyom.Coord(index - 1) * item_h) +
      (item_h / 2);
  begin
    dispatch_left_click (fixture.window, item_x, item_y);
  end click_popup_item;

  procedure test_invalid_direct_selection_is_transactional
    (reporter : in out Clair.Test.Reporter.Context)
  is
    combo : Guiyom.Widget.Combo_Box.Combo_Box_Access := null;
    raised_error : Boolean := False;

    procedure cleanup is
    begin
      if combo /= null then
        declare
          widget : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(combo);
        begin
          Guiyom.Widget.destroy (widget);
          combo := null;
        end;
      end if;
    end cleanup;
  begin
    combo := Guiyom.Widget.Combo_Box.create;
    combo.add_item ("One");
    combo.add_item ("Two");
    combo.add_item ("Three");
    combo.set_selected_index (2);

    begin
      combo.set_selected_index (4);
    exception
      when Program_Error =>
        raised_error := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       raised_error,
       "Out-of-range Combo_Box selection must be rejected explicitly.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       combo.get_selected_index,
       2,
       "Rejected Combo_Box selection must preserve committed selection.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_invalid_direct_selection_is_transactional;

  procedure test_popup_item_click_selects_item_and_closes
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
  begin
    setup_fixture (fixture);
    add_standard_items (fixture);
    open_popup (fixture);

    Clair.Test.Assertions.assert_true
      (reporter,
       fixture.combo.is_expanded,
       "Clicking the Combo_Box must open the popup.");

    click_popup_item (fixture, 2);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       fixture.combo.get_selected_index,
       2,
       "Clicking a popup item must update the owning Combo_Box selection.");

    Clair.Test.Assertions.assert_false
      (reporter,
       fixture.combo.is_expanded,
       "Clicking a popup item must close the Combo_Box popup.");

    cleanup_fixture (fixture);
  exception
    when others =>
      cleanup_fixture (fixture);
      raise;
  end test_popup_item_click_selects_item_and_closes;

  procedure test_clear_items_closes_popup
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
  begin
    setup_fixture (fixture);
    fixture.combo.add_item ("One");
    fixture.combo.add_item ("Two");
    open_popup (fixture);

    Clair.Test.Assertions.assert_true
      (reporter,
       fixture.combo.is_expanded,
       "Clicking the Combo_Box must open the popup.");

    fixture.combo.clear_items;

    Clair.Test.Assertions.assert_false
      (reporter,
       fixture.combo.is_expanded,
       "Clearing items must close the Combo_Box popup.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       fixture.combo.get_item_count,
       0,
       "Clearing items must remove all Combo_Box items.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       fixture.combo.get_selected_index,
       0,
       "Clearing items must clear the Combo_Box selection.");

    cleanup_fixture (fixture);
  exception
    when others =>
      cleanup_fixture (fixture);
      raise;
  end test_clear_items_closes_popup;

  procedure test_empty_model_does_not_open
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
  begin
    setup_fixture (fixture);
    open_popup (fixture);

    Clair.Test.Assertions.assert_false
      (reporter,
       fixture.combo.is_expanded,
       "An empty Combo_Box must not open a popup.");

    cleanup_fixture (fixture);
  exception
    when others =>
      cleanup_fixture (fixture);
      raise;
  end test_empty_model_does_not_open;

  procedure test_popup_height_cap_and_item_mapping
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
    item_height : constant Guiyom.Coord := 32;
    last_center_inside_index : Positive;
    first_outside_index : Positive;
  begin
    setup_fixture (fixture);
    add_many_items (fixture);
    open_popup (fixture);

    Clair.Test.Assertions.assert_true
      (reporter,
       fixture.combo.is_expanded,
       "A populated Combo_Box must open its popup.");

    last_center_inside_index := Positive
      (((200 - 1) - (item_height / 2)) / item_height + 1);
    first_outside_index := last_center_inside_index + 1;

    click_popup_item (fixture, first_outside_index);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       fixture.combo.get_selected_index,
       1,
       "The first item center beyond the cap must remain outside the popup.");

    if not fixture.combo.is_expanded then
      open_popup (fixture);
    end if;

    click_popup_item (fixture, last_center_inside_index);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       fixture.combo.get_selected_index,
       Natural(last_center_inside_index),
       "The last in-range item center must retain logical pointer mapping.");
    Clair.Test.Assertions.assert_false
      (reporter,
       fixture.combo.is_expanded,
       "Selecting an in-range capped popup item must close the popup.");

    cleanup_fixture (fixture);
  exception
    when others =>
      cleanup_fixture (fixture);
      raise;
  end test_popup_height_cap_and_item_mapping;

  procedure test_destroy_while_popup_open
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
  begin
    setup_fixture (fixture);
    fixture.combo.add_item ("One");
    fixture.combo.add_item ("Two");
    open_popup (fixture);

    Clair.Test.Assertions.assert_true
      (reporter,
       fixture.combo.is_expanded,
       "Clicking the Combo_Box must open the popup.");

    Guiyom.Widget.Window.destroy (fixture.window);

    Guiyom.Session.Reference_Runtime_Fixture.finalize (fixture.session);
    fixture.session_initialized := False;

    cleanup_fixture (fixture);
  exception
    when others =>
      cleanup_fixture (fixture);
      raise;
  end test_destroy_while_popup_open;

  procedure test_popup_activation_holds_owner_across_selection_callback
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
    observation : aliased Activation_Observation;
    combo_slot : aliased Guiyom.Widget.Combo_Box.Combo_Box_Access := null;
    impl : Activation_Callback_Combo_Access :=
      new Activation_Callback_Combo;
    owner_ref : Guiyom.Widget.Widget_Access := null;
    baseline_refs : Natural := 0;
    owner_retained : Boolean := False;
  begin
    combo_slot                           :=
      Guiyom.Widget.Combo_Box.Combo_Box_Access(impl);
    fixture.combo                        := combo_slot;
    impl.observation                     := observation'unchecked_access;
    impl.destroy_slot                    := combo_slot'unchecked_access;
    Guiyom.Widget.Combo_Box.initialize (impl.all);

    setup_fixture (fixture);
    add_standard_items (fixture);
    open_popup (fixture);

    Clair.Test.Assertions.assert_true
      (reporter,
       fixture.combo.is_expanded,
       "Activation lifetime probe requires an open Combo_Box popup.");

    owner_ref      := Guiyom.Widget.Widget_Access(combo_slot);
    owner_retained := Guiyom.Widget.retain_live (owner_ref);
    Clair.Test.Assertions.assert_true
      (reporter,
       owner_retained,
       "Activation lifetime probe must retain the Combo_Box storage.");

    if not owner_retained then
      raise Program_Error with
        "Activation lifetime probe could not retain Combo_Box storage.";
    end if;

    baseline_refs :=
      Guiyom.Widget.Tester.active_reference_count_for_test (combo_slot.all);

    impl.armed := True;
    click_popup_item (fixture, 2);
    impl := null;

    -- The callback consumes combo_slot.  Do not leave the fixture with the
    -- stale alias after a successful self-destruction.
    fixture.combo := combo_slot;

    owner_retained := False;
    Guiyom.Widget.release_live (owner_ref);
    owner_ref := null;

    Clair.Test.Assertions.assert_true
      (reporter,
       combo_slot = null,
       "Popup selection callback must be allowed to destroy its Combo_Box.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       observation.callback_count,
       1,
       "Popup activation must emit one semantic selection callback.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       observation.selected_index,
       2,
       "Selection must commit before popup activation callback dispatch.");

    Clair.Test.Assertions.assert_false
      (reporter,
       observation.expanded,
       "Popup dismissal must commit before selection callback dispatch.");

    Clair.Test.Assertions.assert_true
      (reporter,
       observation.active_refs > baseline_refs,
       "Popup activation must retain the Combo_Box across callback dispatch.");

    cleanup_fixture (fixture);
  exception
    when others =>
      impl := null;

      if combo_slot = null then
        fixture.combo := null;
      end if;

      if owner_retained then
        owner_retained := False;
        Guiyom.Widget.release_live (owner_ref);
        owner_ref := null;
      end if;

      cleanup_fixture (fixture);
      raise;
  end test_popup_activation_holds_owner_across_selection_callback;

  procedure test_selection_callback_reentry_preserves_reopened_popup
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
    observation : aliased Activation_Observation;
    impl : Activation_Callback_Combo_Access :=
      new Activation_Callback_Combo;
  begin
    fixture.combo         := Guiyom.Widget.Combo_Box.Combo_Box_Access(impl);
    impl.observation      := observation'unchecked_access;
    impl.reopen_on_change := True;
    Guiyom.Widget.Combo_Box.initialize (impl.all);

    setup_fixture (fixture);
    add_standard_items (fixture);
    open_popup (fixture);

    impl.armed := True;
    click_popup_item (fixture, 2);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       observation.callback_count,
       1,
       "Reentrant selection must dispatch one semantic callback.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       observation.selected_index,
       2,
       "Reentrant callback must observe the committed selection.");

    Clair.Test.Assertions.assert_false
      (reporter,
       observation.expanded,
       "Reentrant callback must start after the old popup is dismissed.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       fixture.combo.get_selected_index,
       2,
       "Reentry must preserve the committed Combo_Box selection.");

    Clair.Test.Assertions.assert_true
      (reporter,
       fixture.combo.is_expanded,
       "Post-callback stale work must not close a popup reopened by reentry.");

    impl := null;
    cleanup_fixture (fixture);
  exception
    when others =>
      impl := null;
      cleanup_fixture (fixture);
      raise;
  end test_selection_callback_reentry_preserves_reopened_popup;

  procedure test_popup_initial_selection_is_scrolled_into_view
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
    selected_index : constant Natural := 10;
    popup_local_y : constant Guiyom.Coord := 184;
  begin
    setup_fixture (fixture);
    add_many_items (fixture);
    fixture.combo.set_selected_index (selected_index);
    open_popup (fixture);

    Clair.Test.Assertions.assert_true
      (reporter,
       fixture.combo.is_expanded,
       "Committed-selection probe requires an open Combo_Box popup.");

    dispatch_left_click
      (fixture.window,
       COMBO_X + 8,
       COMBO_Y + COMBO_H + popup_local_y);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       fixture.combo.get_selected_index,
       selected_index,
       "Popup initial selection must scroll the committed row into view.");

    Clair.Test.Assertions.assert_false
      (reporter,
       fixture.combo.is_expanded,
       "Activating the initially selected popup row must close the popup.");

    cleanup_fixture (fixture);
  exception
    when others =>
      cleanup_fixture (fixture);
      raise;
  end test_popup_initial_selection_is_scrolled_into_view;

  procedure test_keyboard_activation_uses_button_protocol
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;

    procedure exercise_key
      (key  : Guiyom.Events.Standard_Key;
       name : String)
    is
      press : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Key_Press,
         key  =>
           (logical_key => (standard => key, others => <>),
            others      => <>),
         others => <>);
      release : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Key_Release,
         key  =>
           (logical_key => (standard => key, others => <>),
            others      => <>),
         others => <>);
    begin
      for attempt in 1 .. 3 loop
        Guiyom.Widget.Window.Tester.dispatch_event_for_test
          (fixture.window, Guiyom.Events.Key_Press, press'access);
      end loop;

      Clair.Test.Assertions.assert_false
        (reporter,
         fixture.combo.is_expanded,
         name & " repeat presses must not activate before key release.");

      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (fixture.window, Guiyom.Events.Key_Release, release'access);

      Clair.Test.Assertions.assert_true
        (reporter,
         fixture.combo.is_expanded,
         name & " release must emit one Button_Base activation.");

      for attempt in 1 .. 3 loop
        Guiyom.Widget.Window.Tester.dispatch_event_for_test
          (fixture.window, Guiyom.Events.Key_Press, press'access);
      end loop;

      Clair.Test.Assertions.assert_true
        (reporter,
         fixture.combo.is_expanded,
         name & " repeat presses must not toggle an open popup.");

      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (fixture.window, Guiyom.Events.Key_Release, release'access);

      Clair.Test.Assertions.assert_false
        (reporter,
         fixture.combo.is_expanded,
         name & " release must emit exactly one closing activation.");
    end exercise_key;
  begin
    setup_fixture (fixture);
    add_standard_items (fixture);
    fixture.window.request_widget_focus
      (Guiyom.Widget.Widget_Access(fixture.combo));

    exercise_key (Guiyom.Events.Standard_Space, "Space");
    exercise_key (Guiyom.Events.Standard_Enter, "Enter");

    cleanup_fixture (fixture);
  exception
    when others =>
      cleanup_fixture (fixture);
      raise;
  end test_keyboard_activation_uses_button_protocol;

  procedure test_stale_combo_close_preserves_replacement_popup
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
    replacement_owner : Guiyom.Widget.Button.Button_Access := null;
    replacement_popup : Guiyom.Widget.Button.Button_Access := null;
    replacement_id : Guiyom.Widget.Window.Presentation.Overlay_Id :=
      Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
  begin
    setup_fixture (fixture);
    fixture.combo.add_item ("One");
    open_popup (fixture);

    Clair.Test.Assertions.assert_true
      (reporter,
       fixture.combo.is_expanded,
       "Stale-owner probe requires the Combo_Box popup to open first.");

    replacement_owner := Guiyom.Widget.Button.create ("Replacement Owner");
    replacement_popup := Guiyom.Widget.Button.create ("Replacement Popup");
    replacement_popup.set_visible (True);

    Guiyom.Widget.Window.Presentation.show_popup (fixture.window, popup => Guiyom.Widget.Widget_Access(replacement_popup),
       x     => 200,
       y     => 20,
       owner => Guiyom.Widget.Widget_Access(replacement_owner));

    -- Window owns the replacement popup after successful publication.
    replacement_popup := null;
    replacement_id    :=
      Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (fixture.window);

    Clair.Test.Assertions.assert_true
      (reporter,
       replacement_id /= Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID,
       "Replacement popup must publish a new Window overlay identity.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_owner_for_test (fixture.window) =
         Guiyom.Widget.Widget_Access(replacement_owner),
       "Replacement popup must become the authoritative Window popup.");
    Clair.Test.Assertions.assert_false
      (reporter,
       fixture.combo.is_expanded,
       "Replacing the Combo_Box popup must collapse its local visual state.");

    -- The Combo_Box no longer owns the Window's current popup.  A later
    -- cleanup from this stale owner must not close another control's popup.
    fixture.combo.clear_items;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Natural
         (Guiyom.Widget.Window.Tester.popup_overlay_id_for_test
            (fixture.window)),
       Natural(replacement_id),
       "A stale Combo_Box close must not remove a replacement popup.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_owner_for_test (fixture.window) =
         Guiyom.Widget.Widget_Access(replacement_owner),
       "A stale Combo_Box close must preserve the replacement popup owner.");

    Guiyom.Widget.Window.Presentation.hide_popup (fixture.window);
    Guiyom.Widget.Button.destroy (replacement_owner);
    cleanup_fixture (fixture);
  exception
    when others =>
      if not fixture.window.is_null then
        Guiyom.Widget.Window.Presentation.hide_popup (fixture.window);
      end if;

      if replacement_popup /= null then
        Guiyom.Widget.Button.destroy (replacement_popup);
      end if;

      if replacement_owner /= null then
        Guiyom.Widget.Button.destroy (replacement_owner);
      end if;

      cleanup_fixture (fixture);
      raise;
  end test_stale_combo_close_preserves_replacement_popup;

  procedure test_same_owner_replacement_preserves_authoritative_state
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
    old_id : Guiyom.Widget.Window.Presentation.Overlay_Id :=
      Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
    replacement_id : Guiyom.Widget.Window.Presentation.Overlay_Id :=
      Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
    replacement_popup : Guiyom.Widget.Button.Button_Access := null;
    old_publication : Guiyom.Widget.Window.Presentation.Popup_Publication_State;
  begin
    setup_fixture (fixture);
    add_standard_items (fixture);
    open_popup (fixture);

    old_id :=
      Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (fixture.window);
    old_publication := Guiyom.Widget.Window.Presentation.get_popup_publication_state (fixture.window, Guiyom.Widget.Widget_Access(fixture.combo));

    replacement_popup := Guiyom.Widget.Button.create ("Same Owner Popup");
    replacement_popup.set_visible (True);

    Guiyom.Widget.Window.Presentation.show_popup (fixture.window, popup => Guiyom.Widget.Widget_Access(replacement_popup),
       x     => 200,
       y     => 20,
       owner => Guiyom.Widget.Widget_Access(fixture.combo));

    replacement_popup := null;
    replacement_id    :=
      Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (fixture.window);

    Clair.Test.Assertions.assert_true
      (reporter,
       replacement_id /= Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID and then
       replacement_id /= old_id,
       "Same-owner replacement must publish a new popup identity.");

    Guiyom.Widget.Window.Presentation.hide_popup_if_owned_by (fixture.window, Guiyom.Widget.Widget_Access(fixture.combo),
       old_publication.revision);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Natural
         (Guiyom.Widget.Window.Tester.popup_overlay_id_for_test
            (fixture.window)),
       Natural(replacement_id),
       "An old publication revision must not close a newer same-owner popup.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_owner_for_test (fixture.window) =
         Guiyom.Widget.Widget_Access(fixture.combo),
       "Same-owner replacement must remain authoritative for the Combo_Box.");

    Clair.Test.Assertions.assert_true
      (reporter,
       fixture.combo.is_expanded,
       "Old popup teardown must not collapse a newer same-owner publication.");

    fixture.combo.clear_items;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (fixture.window) =
         Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID,
       "Combo_Box close must retire its current publication capability.");

    Clair.Test.Assertions.assert_false
      (reporter,
       fixture.combo.is_expanded,
       "Combo_Box expanded state must follow authoritative Window dismissal.");

    cleanup_fixture (fixture);
  exception
    when others =>
      if not fixture.window.is_null then
        Guiyom.Widget.Window.Presentation.hide_popup (fixture.window);
      end if;

      if replacement_popup /= null then
        Guiyom.Widget.Button.destroy (replacement_popup);
      end if;

      cleanup_fixture (fixture);
      raise;
  end test_same_owner_replacement_preserves_authoritative_state;

  procedure check_reparent_popup_authority
    (reporter : in out Clair.Test.Reporter.Context;
     focused  : Boolean)
  is
    fixture : Combo_Fixture;
    second_window : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    original_popup_id : Guiyom.Widget.Window.Presentation.Overlay_Id :=
      Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
  begin
    setup_fixture (fixture);
    add_standard_items (fixture);
    if focused then
      open_popup (fixture);
    else
      fixture.combo.set_focusable (False);
      fixture.combo.on_clicked;
    end if;

    original_popup_id :=
      Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (fixture.window);

    Clair.Test.Assertions.assert_true
      (reporter,
       original_popup_id /= Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID,
       "Reparent authority probe requires an original Window popup.");

    second_window := Guiyom.Widget.Window.create
                       (context             => fixture.session'unchecked_access,
                        initial_client_size =>
                          (width  => Guiyom.Extent(320),
                           height => Guiyom.Extent(480)),
                        title               => "Combo Box Reparent Target");
    Guiyom.Widget.Window.Tester.arrange_for_test
      (second_window, (x => 0, y => 0, width => 320, height => 480));
    second_window.set_visible (True);

    -- A focused owner retires its original popup before topology publication.
    -- An unfocused publication still keeps its exact original close authority.
    fixture.layout.combo := null;
    second_window.add_child (Guiyom.Widget.Widget_Access(fixture.combo));
    fixture.combo.arrange
      ((x      => COMBO_X,
        y      => COMBO_Y,
        width  => COMBO_W,
        height => COMBO_H));

    Clair.Test.Assertions.assert_true
      (reporter,
       fixture.combo.is_expanded = not focused and then
       not fixture.combo.is_focused,
       "Focused reparenting must close the original popup; an unfocused " &
       "popup must retain its original publication authority.");

    fixture.combo.clear_items;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (fixture.window) =
         Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID,
       "Combo_Box close must retire the popup from its publishing Window.");

    Clair.Test.Assertions.assert_false
      (reporter,
       fixture.combo.is_expanded,
       "Combo_Box must reconcile closed after retiring its old publication.");

    -- second_window owns the reparented Combo_Box.  Destroy it before the
    -- original fixture Window, and clear the stale test alias first.
    fixture.combo := null;
    Guiyom.Widget.Window.destroy (second_window);
    cleanup_fixture (fixture);
  exception
    when others =>
      fixture.combo := null;
      if not second_window.is_null then
        Guiyom.Widget.Window.destroy (second_window);
      end if;
      cleanup_fixture (fixture);
      raise;
  end check_reparent_popup_authority;

  procedure test_reparent_preserves_original_popup_authority
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_reparent_popup_authority (reporter, focused => False);
  end test_reparent_preserves_original_popup_authority;

  procedure test_focused_reparent_retires_popup
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_reparent_popup_authority (reporter, focused => True);
  end test_focused_reparent_retires_popup;

  procedure test_input_reset_cancels_keyboard_activation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key  =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Space, others => <>),
          others => <>),
       others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Release,
       key  =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Space, others => <>),
          others => <>),
       others => <>);
    reset : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Input_Reset, others => <>);
  begin
    setup_fixture (fixture);
    add_standard_items (fixture);
    fixture.window.request_widget_focus
      (Guiyom.Widget.Widget_Access(fixture.combo));

    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.window, Guiyom.Events.Key_Press, press'access);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.window, Guiyom.Events.Input_Reset, reset'access);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.window, Guiyom.Events.Key_Release, release'access);

    Clair.Test.Assertions.assert_false
      (reporter,
       fixture.combo.is_expanded,
       "Input_Reset must cancel a held key without synthesizing activation.");

    cleanup_fixture (fixture);
  exception
    when others =>
      cleanup_fixture (fixture);
      raise;
  end test_input_reset_cancels_keyboard_activation;

  procedure test_first_open_content_fit
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
    text : constant String := "Unselected first line" & ASCII.LF &
      "Unselected second line" & ASCII.LF & "Unselected third line";
    expected : Guiyom.Coord;
    popup : Guiyom.Rect;
    list : Guiyom.Widget.Widget_Access := null;
  begin
    setup_fixture (fixture);
    fixture.combo.add_item ("Short");
    fixture.combo.add_item (text);
    dispatch_left_click (fixture.window, COMBO_X + 8, COMBO_Y + 16);
    list := Guiyom.Widget.Combo_Box.Tester.retain_popup_list_for_test (fixture.combo.all);
    popup := Guiyom.Widget.Window.Tester.popup_geometry_for_test (fixture.window);
    Clair.Test.Assertions.assert_true
      (reporter, fixture.combo.is_expanded and then list /= null and then
       not list.is_visible and then popup.width > 0 and then popup.height > 0,
       "First open publishes a visible loading shell before actual rows are ready.");
    Guiyom.Widget.release_live (list); list := null;
    dispatch_left_click (fixture.window, popup.x + 8, popup.y + 8);
    Clair.Test.Assertions.assert_true
      (reporter, fixture.combo.get_selected_index = 1 and then fixture.combo.is_expanded,
       "Loading shell cannot activate an unprepared popup row.");
    await_popup_ready (fixture);
    expected := expected_row_height (reporter, fixture, text);
    check_popup_geometry (reporter, fixture, expected);
    Clair.Test.Assertions.assert_true
      (reporter, expected > 32 and then fixture.combo.get_selected_index = 1,
       "An unselected multiline item raises all popup rows without changing selection.");
    popup := Guiyom.Widget.Window.Tester.popup_geometry_for_test (fixture.window);
    dispatch_left_click (fixture.window, popup.x + 8, popup.y + expected - 1);
    Clair.Test.Assertions.assert_true
      (reporter, fixture.combo.get_selected_index = 1 and then not fixture.combo.is_expanded,
       "The final coordinate before a row boundary belongs to the first row.");
    open_popup (fixture);
    popup := Guiyom.Widget.Window.Tester.popup_geometry_for_test (fixture.window);
    dispatch_left_click (fixture.window, popup.x + 8, popup.y + expected);
    Clair.Test.Assertions.assert_true
      (reporter, fixture.combo.get_selected_index = 2 and then not fixture.combo.is_expanded,
       "The exact content-sized row boundary activates the second row.");
    cleanup_fixture (fixture);
  exception
    when others =>
      if list /= null then Guiyom.Widget.release_live (list); end if;
      cleanup_fixture (fixture); raise;
  end test_first_open_content_fit;

  procedure test_live_content_fit_demands
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
    text : constant String := "Several ordinary words retain full wrapping in a narrow popup";
    tall : constant String := "One" & ASCII.LF & "Two" & ASCII.LF &
      "Three" & ASCII.LF & "Four" & ASCII.LF & "Five";
    theme : Guiyom.Theme.Definition;
    wide_h, narrow_h, font_h, scale_h, new_h : Guiyom.Coord;
    scale_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Window_Resize,
       resize => (observation =>
         (sequence => 1, text_scale_factor_numerator => 2,
          logical_extent_available => True, logical_width => 104, logical_height => 480,
          physical_extent_available => True, physical_width => 104, physical_height => 480,
          others => <>)),
       others => <>);
  begin
    setup_fixture (fixture);
    fixture.layout.rect.width := 300;
    fixture.combo.arrange (fixture.layout.rect);
    fixture.combo.add_item ("Short");
    fixture.combo.add_item (text);
    open_popup (fixture);
    wide_h := expected_row_height (reporter, fixture, text);
    check_popup_geometry (reporter, fixture, wide_h);
    fixture.layout.rect.width := 104;
    fixture.client.width := 104;
    fixture.window.invalidate_layout;
    await_popup_ready (fixture);
    narrow_h := expected_row_height (reporter, fixture, text);
    check_popup_geometry (reporter, fixture, narrow_h);
    Clair.Test.Assertions.assert_true
      (reporter, narrow_h > wide_h, "Narrow live popup width preserves Word wrapping.");
    theme := fixture.combo.get_theme;
    theme.typography.default_font.size := 28;
    fixture.window.set_theme (theme);
    await_popup_ready (fixture);
    font_h := expected_row_height (reporter, fixture, text);
    check_popup_geometry (reporter, fixture, font_h);
    Clair.Test.Assertions.assert_true
      (reporter, font_h > narrow_h, "Live font change remeasures full popup content.");
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (fixture.window, Guiyom.Events.Window_Resize, scale_event'access);
    await_popup_ready (fixture);
    scale_h := expected_row_height (reporter, fixture, text);
    check_popup_geometry (reporter, fixture, scale_h);
    Clair.Test.Assertions.assert_true
      (reporter, scale_h > font_h, "Live independent text scale remeasures complete popup labels.");
    theme.metrics.control_padding_vertical := theme.metrics.control_padding_vertical + 5;
    fixture.window.set_theme (theme);
    await_popup_ready (fixture);
    check_popup_geometry (reporter, fixture, scale_h + 10);
    fixture.layout.rect.width := 300;
    fixture.client.width := 300;
    fixture.window.invalidate_layout;
    await_popup_ready (fixture);
    fixture.combo.add_item (tall);
    await_popup_ready (fixture);
    new_h := Guiyom.Coord'max
      (expected_row_height (reporter, fixture, text), expected_row_height (reporter, fixture, tall));
    check_popup_geometry (reporter, fixture, new_h);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, fixture.combo.get_selected_index, 1,
       "Live width, typography, text scale, padding and items preserve committed selection.");
    cleanup_fixture (fixture);
  exception
    when others => cleanup_fixture (fixture); raise;
  end test_live_content_fit_demands;

  procedure test_taller_than_viewport
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
    theme : Guiyom.Theme.Definition;
    list : Guiyom.Widget.Widget_Access := null;
    state : Guiyom.Widget.Scroll.Snapshot;
    row_h : Guiyom.Coord;
    popup : Guiyom.Rect;
    -- A deliberately oversized selected row must remain larger than the
    -- popup even with the shorter line metrics supplied by native CoreText.
    text : constant String :=
      "One" & ASCII.LF & "Two" & ASCII.LF & "Three" & ASCII.LF &
      "Four" & ASCII.LF & "Five" & ASCII.LF & "Six" & ASCII.LF &
      "Seven" & ASCII.LF & "Eight" & ASCII.LF & "Nine" & ASCII.LF &
      "Ten" & ASCII.LF & "Eleven" & ASCII.LF & "Twelve";
  begin
    setup_fixture (fixture);
    theme := fixture.combo.get_theme;
    theme.typography.default_font.size := 28;
    fixture.window.set_theme (theme);
    fixture.combo.add_item ("First");
    fixture.combo.add_item (text);
    fixture.combo.add_item ("Last");
    fixture.combo.set_selected_index (3);
    open_popup (fixture);
    row_h := expected_row_height (reporter, fixture, text);
    check_popup_geometry (reporter, fixture, row_h);
    list := Guiyom.Widget.Combo_Box.Tester.retain_popup_list_for_test (fixture.combo.all);
    state := Guiyom.Widget.List_View.Object(list.all).get_vertical_scroll_context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter, row_h > 200 and then state.offset = Guiyom.Extent(2 * row_h),
       "An oversized initially selected row starts at its leading edge.");
    Guiyom.Widget.List_View.Object(list.all).get_vertical_scroll_context.set_offset
      (Guiyom.Coord(state.content_extent - state.viewport_extent));
    await_popup_ready (fixture);
    state := Guiyom.Widget.List_View.Object(list.all).get_vertical_scroll_context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter, state.offset = state.content_extent - state.viewport_extent,
       "The selected oversized row's tail remains reachable by ordinary scrolling.");
    Guiyom.Widget.release_live (list); list := null;
    popup := Guiyom.Widget.Window.Tester.popup_geometry_for_test (fixture.window);
    dispatch_left_click (fixture.window, popup.x + 8, popup.y + popup.height - 1);
    Clair.Test.Assertions.assert_true
      (reporter, fixture.combo.get_selected_index = 3 and then not fixture.combo.is_expanded,
       "The final in-viewport coordinate maps to the oversized tail row.");
    cleanup_fixture (fixture);
  exception
    when others =>
      if list /= null then Guiyom.Widget.release_live (list); end if;
      cleanup_fixture (fixture); raise;
  end test_taller_than_viewport;

  procedure test_pending_work_coalescing_and_close
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
    gate : aliased Work_Gate;
    initial_h : Guiyom.Coord;
  begin
    setup_fixture (fixture);
    add_standard_items (fixture);
    open_popup (fixture);
    initial_h := popup_row_height (fixture);
    await_work_idle (fixture);
    occupy_workers (fixture, gate);
    for frame in 1 .. 8 loop pump_popup (fixture); end loop;
    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Session.Tester.blocking_work_outstanding_for_test (fixture.session), 2,
       "Unchanged visual opportunities do not submit another all-item preparation.");
    fixture.combo.add_item ("A new line" & ASCII.LF & "And another");
    pump_popup (fixture);
    fixture.combo.add_item ("One" & ASCII.LF & "Two" & ASCII.LF & "Three");
    pump_popup (fixture);
    Clair.Test.Assertions.assert_true
      (reporter, not Guiyom.Widget.Combo_Box.Tester.popup_rows_ready_for_test (fixture.combo.all) and then
       Guiyom.Session.Tester.blocking_work_outstanding_for_test (fixture.session) = 3,
       "Newer demands coalesce while one popup Work waits behind occupied workers.");
    fixture.combo.on_clicked;
    Clair.Test.Assertions.assert_false
      (reporter, fixture.combo.is_expanded, "Close retires a popup with pending Work.");
    gate.release_all;
    await_work_idle (fixture);
    Clair.Test.Assertions.assert_true
      (reporter, not fixture.combo.is_expanded and then
       Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (fixture.window) =
         Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID,
       "Settling stale pending Work never reopens a dismissed popup.");
    for cycle in 1 .. 3 loop
      open_popup (fixture);
      Clair.Test.Assertions.assert_true
        (reporter, popup_row_height (fixture) > initial_h,
         "Reopening measures the newest model after stale preparation retires.");
      fixture.combo.on_clicked;
      await_work_idle (fixture);
    end loop;
    cleanup_fixture (fixture);
  exception
    when others => gate.release_all; cleanup_fixture (fixture); raise;
  end test_pending_work_coalescing_and_close;

  procedure test_queue_rejection_recovery
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
    gate : aliased Work_Gate;
  begin
    setup_fixture (fixture);
    add_standard_items (fixture);
    occupy_workers (fixture, gate, 10);
    dispatch_left_click (fixture.window, COMBO_X + 8, COMBO_Y + 16);
    pump_popup (fixture);
    Clair.Test.Assertions.assert_true
      (reporter, fixture.combo.is_expanded and then
       not Guiyom.Widget.Combo_Box.Tester.popup_rows_ready_for_test (fixture.combo.all),
       "Queue rejection retains a noninteractive terminal failure shell.");
    gate.release_all;
    await_work_idle (fixture);
    for frame in 1 .. 4 loop pump_popup (fixture); end loop;
    Clair.Test.Assertions.assert_false
      (reporter, Guiyom.Widget.Combo_Box.Tester.popup_rows_ready_for_test (fixture.combo.all),
       "Capacity return does not silently retry the failed popup demand.");
    fixture.combo.on_clicked;
    open_popup (fixture);
    check_popup_geometry (reporter, fixture, 32);
    cleanup_fixture (fixture);
  exception
    when others => gate.release_all; cleanup_fixture (fixture); raise;
  end test_queue_rejection_recovery;

  procedure test_pending_replacement_and_reparent
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure exercise (reparent : Boolean) is
      fixture : Combo_Fixture;
      gate : aliased Work_Gate;
      list : Guiyom.Widget.Widget_Access := null;
      replacement : Guiyom.Widget.Button.Button_Access := null;
      second_window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
      publication : Guiyom.Widget.Window.Presentation.Overlay_Id;

      procedure cleanup is
      begin
        gate.release_all;
        if list /= null then Guiyom.Widget.release_live (list); list := null; end if;
        if replacement /= null then Guiyom.Widget.Button.destroy (replacement); end if;
        if not second_window.is_null then
          fixture.combo := null;
          Guiyom.Widget.Window.destroy (second_window);
        end if;
        cleanup_fixture (fixture);
      end cleanup;
    begin
      setup_fixture (fixture);
      add_standard_items (fixture);
      occupy_workers (fixture, gate);
      fixture.combo.set_focusable (False);
      fixture.combo.on_clicked;
      pump_popup (fixture);
      list := Guiyom.Widget.Combo_Box.Tester.retain_popup_list_for_test (fixture.combo.all);
      Clair.Test.Assertions.assert_equal_natural
        (reporter, Guiyom.Session.Tester.blocking_work_outstanding_for_test (fixture.session), 3,
         "The stale-publication probe owns one queued Combo preparation.");
      if reparent then
        second_window := Guiyom.Widget.Window.create
          (context => fixture.session'Unchecked_Access,
           initial_client_size => (320, 480), title => "Pending Combo reparent");
        fixture.layout.combo := null;
        second_window.add_child (Guiyom.Widget.Widget_Access(fixture.combo));
        Guiyom.Widget.Window.Tester.arrange_for_test (second_window, (0, 0, 320, 480));
      else
        replacement := Guiyom.Widget.Button.create ("New same-owner popup");
        Guiyom.Widget.Window.Presentation.show_popup
          (fixture.window, Guiyom.Widget.Widget_Access(replacement), 200, 20,
           owner => Guiyom.Widget.Widget_Access(fixture.combo));
        replacement := null;
      end if;
      publication := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (fixture.window);
      gate.release_all;
      await_work_idle (fixture);
      Clair.Test.Assertions.assert_true
        (reporter, (not reparent or else not list.is_visible) and then
         Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (fixture.window) = publication,
         "Stale completion cannot expose old rows or replace current popup authority.");
      if reparent then
        Clair.Test.Assertions.assert_true
          (reporter, Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (second_window) =
            Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID,
           "Old preparation cannot publish into the owner's new Window.");
        fixture.layout.combo := Guiyom.Widget.Widget_Access(fixture.combo);
        fixture.layout.add_child (Guiyom.Widget.Widget_Access(fixture.combo));
        await_popup_ready (fixture);
        Clair.Test.Assertions.assert_true
          (reporter, Guiyom.Widget.Combo_Box.Tester.popup_rows_ready_for_test
             (fixture.combo.all) and then
           Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (fixture.window) = publication,
           "Returning to the surviving popup resumes preparation after stale Work settles.");
      end if;
      fixture.combo.clear_items;
      Clair.Test.Assertions.assert_false
        (reporter, fixture.combo.is_expanded,
         "Owner cleanup still retires the exact surviving publication.");
      cleanup;
    exception
      when others => cleanup; raise;
    end exercise;
  begin
    exercise (False);
    exercise (True);
  end test_pending_replacement_and_reparent;

  procedure test_preparation_provider_failures
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure exercise (shape_failure : Boolean) is
      fixture : Combo_Fixture;
      gate : aliased Work_Gate;
      root : Guiyom.Widget.Widget_Access := null;
      original : Guiyom.Text_Layout_Factory.Factory_Access := null;
      provider : constant Guiyom.Text_Layout_Provider.Provider_Access :=
        Guiyom.Text_Layout.Reference_Provider.get_provider;
      acquired : Boolean := False;
      bound : Boolean := False;
      notice : Boolean := False;
      before, after : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
      status : Clair.Status.Code;
      remaining : Natural;
      deadline : Ada.Real_Time.Time;

      procedure restore_provider is
      begin
        Guiyom.Text_Layout.Reference_Provider.fail_create_on (0);
        Guiyom.Text_Layout.Reference_Provider.fail_compute_on (0);
        if bound then
          Guiyom.Widget.Window.Presentation.hide_popup (fixture.window);
          root.bind_text_layout_factory (original);
          bound := False;
        end if;
        if root /= null then Guiyom.Widget.release_live (root); root := null; end if;
        if acquired then
          status := provider.release;
          if status /= Clair.Status.OK then
            raise Program_Error with "Test text provider release failed";
          end if;
          acquired := False;
        end if;
      end restore_provider;
    begin
      setup_fixture (fixture);
      Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
      status := provider.acquire;
      if status /= Clair.Status.OK then
        raise Program_Error with "Test text provider acquire failed";
      end if;
      acquired := True;
      root := Guiyom.Widget.Window.Tester.retain_widget_for_test (fixture.window);
      original := root.get_text_layout_factory;
      root.bind_text_layout_factory (Guiyom.Text_Layout.Reference_Provider.get_factory);
      bound := True;
      add_standard_items (fixture);
      occupy_workers (fixture, gate);
      dispatch_left_click (fixture.window, COMBO_X + 8, COMBO_Y + 16);
      pump_popup (fixture);
      before := Guiyom.Text_Layout.Reference_Provider.diagnostics;
      if shape_failure then
        Guiyom.Text_Layout.Reference_Provider.fail_compute_on (before.compute_attempts + 1);
      else
        Guiyom.Text_Layout.Reference_Provider.fail_create_on
          (before.create_attempts + 1, out_of_memory => True);
      end if;
      gate.release_all;
      deadline := Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (3.0);
      loop
        exit when Guiyom.Session.Tester.blocking_work_is_idle_for_test (fixture.session);
        if Ada.Real_Time.Clock >= deadline then
          raise Program_Error with "Failed Combo preparation did not settle";
        end if;
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, Guiyom.Session.Tester.blocking_failure_pending_for_test (fixture.session),
         "Scratch allocation or shaping failure remains explicitly reported.");
      begin
        remaining := Guiyom.Session.Tester.blocking_work_outstanding_for_test (fixture.session);
      exception
        when Program_Error => notice := True;
      end;
      remaining := Guiyom.Session.Tester.blocking_work_outstanding_for_test (fixture.session);
      Clair.Test.Assertions.assert_true
        (reporter, notice and then remaining = 0,
         "A cleaned preparation failure reports once and returns its Session admission.");
      Guiyom.Text_Layout.Reference_Provider.fail_create_on (0);
      Guiyom.Text_Layout.Reference_Provider.fail_compute_on (0);
      pump_popup (fixture);
      after := Guiyom.Text_Layout.Reference_Provider.diagnostics;
      Clair.Test.Assertions.assert_true
        (reporter, fixture.combo.is_expanded and then
         not Guiyom.Widget.Combo_Box.Tester.popup_rows_ready_for_test (fixture.combo.all) and then
         after.provider_references = 1 and then
         after.live_layouts = before.live_layouts,
         "Failed rows remain hidden and known scratch resources and Provider share are released.");
      for frame in 1 .. 3 loop pump_popup (fixture); end loop;
      Clair.Test.Assertions.assert_equal_natural
        (reporter, Guiyom.Session.Tester.blocking_work_outstanding_for_test (fixture.session), 0,
         "A failed provider demand does not poll or retry on unchanged frames.");
      fixture.combo.on_clicked;
      open_popup (fixture);
      Clair.Test.Assertions.assert_true
        (reporter, Guiyom.Widget.Combo_Box.Tester.popup_rows_ready_for_test (fixture.combo.all),
         "Explicit reopen recovers after a non-quarantining preparation failure.");
      await_work_idle (fixture);
      fixture.combo.on_clicked;
      await_work_idle (fixture);
      before := Guiyom.Text_Layout.Reference_Provider.diagnostics;
      for cycle in 1 .. 3 loop
        fixture.combo.add_item ("Repeated preparation" & Integer'Image(cycle));
        open_popup (fixture);
        fixture.combo.on_clicked;
        await_work_idle (fixture);
        after := Guiyom.Text_Layout.Reference_Provider.diagnostics;
        Clair.Test.Assertions.assert_true
          (reporter, after.live_layouts = before.live_layouts and then
           after.provider_references = before.provider_references and then
           after.create_successes - after.destroy_successes = after.live_layouts,
           "Repeated add/open/close returns scratch resources to the closed baseline.");
      end loop;
      restore_provider;
      after := Guiyom.Text_Layout.Reference_Provider.diagnostics;
      Clair.Test.Assertions.assert_true
        (reporter, after.live_layouts = 0 and then after.provider_references = 0,
         "Fixture restores its exact original factory before releasing the test Provider.");
      cleanup_fixture (fixture);
    exception
      when others =>
        gate.release_all;
        restore_provider;
        cleanup_fixture (fixture);
        raise;
    end exercise;
  begin
    exercise (False);
    exercise (True);
  end test_preparation_provider_failures;

  procedure test_reentrant_scroll_activation_preserves_replacement
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
    list : Guiyom.Widget.Widget_Access := null;
    observer : Guiyom.Widget.Widget_Access := null;
    scroll : Guiyom.Widget.Scroll.Context_Lease;
    scroll_held, observer_attached : Boolean := False;
    armed : Boolean := False;
    callbacks : Natural := 0;
    original, replacement : Guiyom.Widget.Window.Presentation.Overlay_Id :=
      Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
    popup : Guiyom.Rect;

    procedure replace_during_scroll is
    begin
      if not armed then return; end if;
      armed := False;
      callbacks := callbacks + 1;
      fixture.combo.on_clicked;
      fixture.combo.on_clicked;
      replacement :=
        Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (fixture.window);
    end replace_during_scroll;

    cleanup_started, cleanup_finished : Boolean := False;

    procedure cleanup
      (primary : Ada.Exceptions.Exception_Occurrence := Ada.Exceptions.Null_Occurrence) is
    begin
      if cleanup_finished then
        return;
      elsif cleanup_started then
        raise Program_Error with "Borrowed Scroll fixture cleanup already failed";
      end if;
      cleanup_started := True;
      armed := False;
      if observer_attached then
        Guiyom.Widget.Scroll.detach (scroll, observer);
        if not Guiyom.Widget.Scroll.observer_detached (scroll, observer) then
          raise Program_Error with "Borrowed Scroll subscription is still pending";
        end if;
        observer_attached := False;
      end if;
      if scroll_held then
        Guiyom.Widget.Scroll.release (scroll);
        scroll_held := False;
      end if;
      if observer /= null then
        Guiyom.Widget.destroy (observer);
        if observer /= null then
          raise Program_Error with "Borrowed Scroll observer teardown remains pending";
        end if;
      end if;
      if list /= null then
        Guiyom.Widget.release_live (list);
        list := null;
      end if;
      cleanup_fixture (fixture);
      cleanup_finished := True;
    exception
      when secondary : others =>
        -- A late release may already have consumed its raw token. Do not
        -- return to a caller that could replay it or unwind borrowed storage.
        stop_failed_scroll_fixture(primary, secondary);
    end cleanup;
  begin
    setup_fixture (fixture);
    add_many_items (fixture);
    open_popup (fixture);
    original := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (fixture.window);
    popup := Guiyom.Widget.Window.Tester.popup_geometry_for_test (fixture.window);
    list := Guiyom.Widget.Combo_Box.Tester.retain_popup_list_for_test (fixture.combo.all);
    Guiyom.Widget.List_View.Object(list.all).get_vertical_scroll_context.acquire (scroll);
    scroll_held := True;
    observer := Guiyom.Widget.Tester.create_root_endpoint_probe
      (layout_callback => replace_during_scroll'Unrestricted_Access);
    Guiyom.Widget.Scroll.attach (scroll, observer);
    observer_attached := True;
    Clair.Test.Assertions.assert_true
      (reporter, popup.height = 200 and then popup_row_height (fixture) = 32,
       "The bottom popup coordinate addresses a partially visible seventh row.");
    armed := True;
    -- Use Window traversal: its retained old overlay can survive a replacement
    -- while List selection's ensure-visible notification reenters the owner.
    dispatch_left_click (fixture.window, popup.x + 8, popup.y + popup.height - 1);
    Clair.Test.Assertions.assert_true
      (reporter, callbacks = 1 and then replacement /= original and then
       replacement /= Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID,
       "Selecting a partial row emits one Scroll callback that publishes a replacement.");
    Clair.Test.Assertions.assert_true
      (reporter, fixture.combo.get_selected_index = 1 and then
       fixture.combo.is_expanded and then
       Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (fixture.window) = replacement,
       "Old row activation cannot select or close a reentrantly replaced popup.");
    await_popup_ready (fixture);
    cleanup;
  exception
    when primary : others =>
      cleanup(primary);
      raise;
  end test_reentrant_scroll_activation_preserves_replacement;

  procedure test_empty_item_popup_width
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
    popup : Guiyom.Rect;
  begin
    setup_fixture (fixture);
    fixture.combo.add_item ("");
    open_popup (fixture);
    popup := Guiyom.Widget.Window.Tester.popup_geometry_for_test
      (fixture.window);
    Clair.Test.Assertions.assert_true
      (reporter, popup.width = COMBO_W,
       "Empty item popup uses the anchor width, not the wider client.");
    cleanup_fixture (fixture);
  exception
    when others =>
      cleanup_fixture (fixture);
      raise;
  end test_empty_item_popup_width;

  procedure test_bottom_anchor_popup_above
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
    popup : Guiyom.Rect;
  begin
    setup_fixture (fixture);
    fixture.combo.add_item ("");
    fixture.layout.rect.y := 440;
    fixture.layout.arrange ((0, 0, 320, 480));
    Guiyom.Widget.Combo_Box.on_clicked (fixture.combo.all);
    await_popup_ready (fixture);
    popup := Guiyom.Widget.Window.Tester.popup_geometry_for_test
      (fixture.window);
    Clair.Test.Assertions.assert_true
      (reporter, popup.height >= 32 and then
       popup.y + popup.height = fixture.layout.rect.y,
       "A bottom anchor opens the complete popup above without overlap.");
    cleanup_fixture (fixture);
  exception
    when others =>
      cleanup_fixture (fixture);
      raise;
  end test_bottom_anchor_popup_above;

  procedure test_natural_width_and_wrapped_height
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Ada.Strings.Unbounded;
    type Text_Array is array (Positive range <>) of Unbounded_String;
    texts : constant Text_Array :=
      [To_Unbounded_String (""),
       To_Unbounded_String ("Short"),
       To_Unbounded_String
         ("A long translated option keeps every ordinary word available " &
          "when its natural width exceeds the client"),
       To_Unbounded_String
         ("First hard line" & ASCII.LF & "A wider second hard line"),
       To_Unbounded_String ("한글 日本語 العربية é fallback")];

    procedure exercise
      (text        : String;
       numerator   : Positive;
       denominator : Positive)
    is
      fixture : Combo_Fixture;
      layout : Guiyom.Text_Layout.Layout_Access := null;
      factory : Guiyom.Text_Layout_Factory.Factory_Access;
      status : Clair.Status.Code;
      natural : Guiyom.Text_Layout.Extents;
      wrapped : Guiyom.Text_Layout.Extents;
      expected_width : Guiyom.Coord;
      expected_height : Guiyom.Coord;
      popup : Guiyom.Rect;
      theme : Guiyom.Theme.Definition;
      event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Window_Resize,
         resize => (observation =>
           (source_generation => 0, rejected_show_revision => 0,
            sequence => 1,
            display_scale_numerator => Interfaces.Integer_32(numerator),
            display_scale_denominator => Interfaces.Integer_32(denominator),
            logical_extent_available => True,
            logical_width => 320, logical_height => 480,
            physical_extent_available => True,
            physical_width => Interfaces.Integer_64
              (320 * numerator / denominator),
            physical_height => Interfaces.Integer_64
              (480 * numerator / denominator),
            others => <>)),
         others => <>);

      procedure cleanup is
      begin
        if layout /= null then
          status := factory.destroy_layout (layout);
          if status /= Clair.Status.OK then
            raise Program_Error with "Reference Layout cleanup failed";
          end if;
        end if;
        cleanup_fixture (fixture);
      end cleanup;
    begin
      setup_fixture (fixture);
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (fixture.window, Guiyom.Events.Window_Resize, event'access);
      fixture.combo.add_item ("");
      fixture.combo.add_item (text);
      theme := fixture.combo.get_theme;
      factory := fixture.combo.get_text_layout_factory;
      status := factory.create_layout (layout);
      if status /= Clair.Status.OK then
        raise Program_Error with "Reference Layout creation failed";
      end if;
      layout.set_font_description
        (Guiyom.Fonts.scale_description
           (theme.typography.default_font,
            fixture.combo.get_scales.text_scale_factor));
      layout.set_text (text);
      layout.set_wrap_mode (Guiyom.Text_Layout.None);
      layout.set_max_width (-1);
      natural := layout.get_extents;
      expected_width := Guiyom.Coord'min
        (320, Guiyom.Coord'max (COMBO_W, natural.width + 24));
      layout.set_wrap_mode (Guiyom.Text_Layout.Word);
      layout.set_max_width (Guiyom.Coord'max (0, expected_width - 24));
      wrapped := layout.get_extents;
      expected_height := Guiyom.Coord'max
        (32, wrapped.height +
         2 * Guiyom.Coord(theme.metrics.control_padding_vertical));
      open_popup (fixture);
      popup := Guiyom.Widget.Window.Tester.popup_geometry_for_test
        (fixture.window);
      Clair.Test.Assertions.assert_true
        (reporter, popup.width = expected_width,
         "Widest unselected text sets width with actual logical insets.");
      Clair.Test.Assertions.assert_equal_natural
        (reporter, fixture.combo.get_selected_index, 1,
         "Natural width preparation preserves the empty selected item.");
      check_popup_geometry (reporter, fixture, expected_height);
      cleanup;
    exception
      when others =>
        cleanup;
        raise;
    end exercise;
  begin
    for text of texts loop
      exercise (To_String (text), 1, 1);
      exercise (To_String (text), 5, 4);
      exercise (To_String (text), 2, 1);
    end loop;
  end test_natural_width_and_wrapped_height;

  procedure test_placement_changes_reuse_preparation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
    gate : aliased Work_Gate;
    theme : Guiyom.Theme.Definition;
    popup : Guiyom.Rect;
  begin
    setup_fixture (fixture);
    add_standard_items (fixture);
    open_popup (fixture);
    await_work_idle (fixture);
    occupy_workers (fixture, gate);
    fixture.layout.rect.x := 80;
    fixture.layout.rect.y := 300;
    fixture.client.height := 400;
    fixture.window.invalidate_layout;
    pump_popup (fixture);
    theme := fixture.combo.get_theme;
    theme.palette.text := Guiyom.COLOR_WHITE;
    fixture.window.set_theme (theme);
    for frame in 1 .. 4 loop
      pump_popup (fixture);
    end loop;
    popup := Guiyom.Widget.Window.Tester.popup_geometry_for_test
      (fixture.window);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (fixture.session) = 2 and then
       Guiyom.Widget.Combo_Box.Tester.popup_rows_ready_for_test
         (fixture.combo.all) and then
       popup.x = 80 and then popup.y + popup.height = 300,
       "Position, vertical room and palette reuse the ready text scan.");
    gate.release_all;
    await_work_idle (fixture);
    cleanup_fixture (fixture);
  exception
    when others =>
      gate.release_all;
      cleanup_fixture (fixture);
      raise;
  end test_placement_changes_reuse_preparation;

  procedure test_anchor_width_invalidates_preparation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
    gate : aliased Work_Gate;
    popup : Guiyom.Rect;
  begin
    setup_fixture (fixture);
    fixture.combo.add_item ("");
    open_popup (fixture);
    fixture.layout.rect.width := 240;
    fixture.window.invalidate_layout;
    await_popup_ready (fixture);
    popup := Guiyom.Widget.Window.Tester.popup_geometry_for_test
      (fixture.window);
    Clair.Test.Assertions.assert_true
      (reporter, popup.width = 240,
       "Anchor-only widening updates the popup without a client change.");
    fixture.layout.rect.width := 400;
    fixture.window.invalidate_layout;
    await_popup_ready (fixture);
    await_work_idle (fixture);
    occupy_workers (fixture, gate);
    fixture.layout.rect.width := 500;
    fixture.window.invalidate_layout;
    pump_popup (fixture);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (fixture.session) = 3 and then
       not Guiyom.Widget.Combo_Box.Tester.popup_rows_ready_for_test
         (fixture.combo.all),
       "A changed raw anchor width supersedes preparation beyond the cap.");
    gate.release_all;
    await_popup_ready (fixture);
    popup := Guiyom.Widget.Window.Tester.popup_geometry_for_test
      (fixture.window);
    Clair.Test.Assertions.assert_true
      (reporter, popup.width = 320,
       "An oversized anchor remains constrained by the client.");
    cleanup_fixture (fixture);
  exception
    when others =>
      gate.release_all;
      cleanup_fixture (fixture);
      raise;
  end test_anchor_width_invalidates_preparation;

  procedure test_zero_area_popup_is_inert
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
    width_gate : aliased Work_Gate;
    height_gate : aliased Work_Gate;
    list : Guiyom.Widget.Widget_Access := null;

    procedure assert_inert (check_paint : Boolean := False) is
      popup : Guiyom.Widget.Widget_Access := null;
      state : Guiyom.Widget.Window.Presentation.Popup_Publication_State;
      batch : Guiyom.Render_Commands.Batch;
    begin
      Clair.Test.Assertions.assert_true
        (reporter, list /= null and then not list.is_visible and then
         not Guiyom.Widget.Combo_Box.Tester.popup_rows_ready_for_test
           (fixture.combo.all),
         "Zero-area popup exposes neither ready nor visible rows.");
      Guiyom.Widget.List_View.Object'Class(list.all).on_item_activated (2);
      Clair.Test.Assertions.assert_true
        (reporter, fixture.combo.is_expanded and then
         fixture.combo.get_selected_index = 1,
         "Retained zero-area List cannot activate a row.");
      if check_paint then
        Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
          (fixture.window, Guiyom.Widget.Widget_Access(fixture.combo),
           popup, state);
        if popup = null then
          raise Program_Error with "Missing zero-area popup";
        end if;
        popup.draw (batch);
        Clair.Test.Assertions.assert_equal_natural
          (reporter, Natural(batch.commands.Length), 0,
           "Prepared zero-height popup paints no stale loading content.");
        Guiyom.Render_Commands.clear (batch);
        Guiyom.Widget.release_live (popup);
        popup := null;
      end if;
    exception
      when others =>
        Guiyom.Render_Commands.clear (batch);
        if popup /= null then
          Guiyom.Widget.release_live (popup);
        end if;
        raise;
    end assert_inert;

    procedure cleanup is
    begin
      width_gate.release_all;
      height_gate.release_all;
      if list /= null then
        Guiyom.Widget.release_live (list);
        list := null;
      end if;
      cleanup_fixture (fixture);
    end cleanup;
  begin
    setup_fixture (fixture);
    add_standard_items (fixture);
    fixture.client.width := 0;
    fixture.window.invalidate_layout;
    pump_popup (fixture);
    occupy_workers (fixture, width_gate);
    fixture.combo.on_clicked;
    pump_popup (fixture);
    list := Guiyom.Widget.Combo_Box.Tester.retain_popup_list_for_test
      (fixture.combo.all);
    assert_inert;
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (fixture.session), 2,
       "A zero-width client does not submit a text preparation scan.");
    Guiyom.Widget.release_live (list);
    list := null;
    fixture.combo.on_clicked;
    Clair.Test.Assertions.assert_false
      (reporter, fixture.combo.is_expanded,
       "Owner toggle dismisses the zero-width status shell.");
    fixture.client.width := 320;
    fixture.window.invalidate_layout;
    pump_popup (fixture);
    fixture.combo.on_clicked;
    pump_popup (fixture);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (fixture.session), 3,
       "Restoring positive width admits exactly one preparation.");
    width_gate.release_all;
    await_popup_ready (fixture);
    await_work_idle (fixture);
    occupy_workers (fixture, height_gate);
    list := Guiyom.Widget.Combo_Box.Tester.retain_popup_list_for_test
      (fixture.combo.all);
    fixture.layout.rect.y := 0;
    fixture.client.height := Guiyom.Extent(COMBO_H);
    fixture.window.invalidate_layout;
    pump_popup (fixture);
    assert_inert (check_paint => True);
    fixture.client.height := 480;
    fixture.window.invalidate_layout;
    pump_popup (fixture);
    Clair.Test.Assertions.assert_true
      (reporter, list.is_visible and then
       Guiyom.Widget.Combo_Box.Tester.popup_rows_ready_for_test
         (fixture.combo.all) and then
       Guiyom.Session.Tester.blocking_work_outstanding_for_test
         (fixture.session) = 2,
       "Restoring vertical room reuses the prepared text without a scan.");
    fixture.client.height := Guiyom.Extent(COMBO_H);
    fixture.window.invalidate_layout;
    pump_popup (fixture);
    assert_inert;
    Guiyom.Widget.release_live (list);
    list := null;
    dispatch_left_click (fixture.window, 300, 10);
    Clair.Test.Assertions.assert_false
      (reporter, fixture.combo.is_expanded,
       "Outside click dismisses a popup with no vertical room.");
    height_gate.release_all;
    await_work_idle (fixture);
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_zero_area_popup_is_inert;

  procedure test_item_foreground_projection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Combo_Fixture;
    list, row, label : Guiyom.Widget.Widget_Access := null;
    batch : Guiyom.Render_Commands.Batch;
    color : Guiyom.Color_RGBA;
    font : Guiyom.Fonts.Description;
    ready : Boolean;
    definition : constant Guiyom.Theme.Definition := Guiyom.Theme.Guiyom.dark;
    procedure release_slot (slot : in out Guiyom.Widget.Widget_Access) is
      held : constant Guiyom.Widget.Widget_Access := slot;
    begin
      slot := null;
      if held /= null then Guiyom.Widget.release_live (held); end if;
    end release_slot;

    procedure cleanup is
      failed : Boolean := False;
      primary : Ada.Exceptions.Exception_Occurrence;
      procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
      begin
        if not failed then
          Ada.Exceptions.Save_Occurrence (primary, error);
          failed := True;
        end if;
      end remember;
    begin
      begin Guiyom.Render_Commands.clear (batch);
      exception when error : others => remember (error); end;
      begin release_slot (label);
      exception when error : others => remember (error); end;
      begin release_slot (row);
      exception when error : others => remember (error); end;
      begin release_slot (list);
      exception when error : others => remember (error); end;
      begin cleanup_fixture (fixture);
      exception when error : others => remember (error); end;
      if failed then Ada.Exceptions.Reraise_Occurrence (primary); end if;
    end cleanup;

  begin
    setup_fixture (fixture);
    fixture.window.set_theme (definition);
    fixture.combo.add_item ("First");
    fixture.combo.add_item ("Second");
    open_popup (fixture);
    list := Guiyom.Widget.Combo_Box.Tester.retain_popup_list_for_test
      (fixture.combo.all);
    row := Guiyom.Widget.Tester.retain_child_for_test (list.all, 1);
    label := Guiyom.Widget.Tester.retain_child_for_test (row.all, 1);
    list.draw (batch);
    Guiyom.Widget.Label.Tester.capture_layout_state_for_test
      (Guiyom.Widget.Label.Object(label.all), color, font, ready);
    Clair.Test.Assertions.assert_true
      (reporter, ready and then color = definition.palette.selection_fg,
       "Dark selected Combo content uses the selection foreground.");
    Guiyom.Render_Commands.clear (batch);
    Guiyom.Widget.List_View.Object(list.all).set_selected_index (2);
    -- Deliberately draw without rebind/arrange: only semantic paint changed.
    list.draw (batch);
    Guiyom.Widget.Label.Tester.capture_layout_state_for_test
      (Guiyom.Widget.Label.Object(label.all), color, font, ready);
    Clair.Test.Assertions.assert_true
      (reporter, ready and then color = definition.palette.item_fg(Guiyom.Theme.Normal),
       "Reused Combo content restores its ordinary foreground without rebind.");
    cleanup;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin cleanup; exception when others => null; end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end test_item_foreground_projection;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Built-in item foreground projection",
       test_item_foreground_projection'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Anchor-only popup width dependency",
       test_anchor_width_invalidates_preparation'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Zero-area popup rows remain inert and dismissible",
       test_zero_area_popup_is_inert'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "Natural popup width and allocated Word-wrapped height",
       test_natural_width_and_wrapped_height'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Popup placement and palette reuse prepared content",
       test_placement_changes_reuse_preparation'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "Empty item popup preserves anchor width",
       test_empty_item_popup_width'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Bottom anchor popup selects room above",
       test_bottom_anchor_popup_above'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "Reentrant Scroll activation preserves replacement popup", test_reentrant_scroll_activation_preserves_replacement'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Async first-open content fit and row hit boundaries", test_first_open_content_fit'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Live popup content-fit demands", test_live_content_fit_demands'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Popup row larger than viewport", test_taller_than_viewport'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Pending popup Work coalescing and dismissal", test_pending_work_coalescing_and_close'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Popup queue rejection and reopen recovery", test_queue_rejection_recovery'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Focused Combo_Box reparent retires original popup",
       test_focused_reparent_retires_popup'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Reparent preserves original Combo_Box popup authority",
       test_reparent_preserves_original_popup_authority'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Keyboard activation follows Button_Base repeat semantics",
       test_keyboard_activation_uses_button_protocol'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Input reset cancels held keyboard activation",
       test_input_reset_cancels_keyboard_activation'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Popup initial selection is scrolled into view",
       test_popup_initial_selection_is_scrolled_into_view'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Selection callback reentry preserves reopened popup",
       test_selection_callback_reentry_preserves_reopened_popup'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Same-owner replacement preserves authoritative popup state",
       test_same_owner_replacement_preserves_authoritative_state'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Stale Combo_Box close preserves replacement popup",
       test_stale_combo_close_preserves_replacement_popup'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Popup activation holds owner across selection callback",
       test_popup_activation_holds_owner_across_selection_callback'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Invalid direct Combo_Box selection is transactional",
       test_invalid_direct_selection_is_transactional'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Popup item click selects item and closes popup",
       test_popup_item_click_selects_item_and_closes'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Clear items closes popup",
       test_clear_items_closes_popup'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Empty model does not open popup",
       test_empty_model_does_not_open'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Popup height cap and item mapping",
       test_popup_height_cap_and_item_mapping'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Destroy while popup open",
       test_destroy_while_popup_open'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "Pending popup replacement and reparent fencing", test_pending_replacement_and_reparent'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Popup scratch allocation and shaping failure recovery", test_preparation_provider_failures'access);
  end run;

end Tests.Combo_Box_Popup;

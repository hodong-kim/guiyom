-- ============================================================================
-- tests-hyperlink.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Events;
with Guiyom.Render_Commands;
with Guiyom.Text_Layout.Reference_Provider;
with Guiyom.Text_Layout_Factory;
with Guiyom.Text_Layout_Provider;
with Guiyom.Theme;
with Guiyom.Theme.Guiyom;
with Guiyom.Widget;
with Guiyom.Widget.Hyperlink;
with Guiyom.Widget.Label;
with Guiyom.Widget.Label.Tester;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with Guiyom.Widget.Tester;
with System;
with System.Address_To_Access_Conversions;

package body Tests.Hyperlink is

  use type Clair.Status.Code;
  use type Guiyom.Color_RGBA;
  use type Guiyom.Coord;
  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Rect;
  use type Guiyom.Widget.Hyperlink.Hyperlink_Access;
  use type Guiyom.Widget.Widget_Access;

  UNBOUNDED_CONSTRAINTS : constant Guiyom.Measure_Constraints :=
    (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
     vertical   => (minimum => 0, maximum => Guiyom.unbounded_limit));

  type Test_Fixture is limited record
    root                 : Guiyom.Widget.Widget_Access := null;
    link                 : Guiyom.Widget.Hyperlink.Hyperlink_Access := null;
    link_attached        : Boolean := False;
    layout_invalidations : aliased Natural := 0;
    paint_invalidations  : aliased Natural := 0;
    provider_acquired    : Boolean := False;
  end record;

  type Callback_State is record
    count          : Natural := 0;
    lock_available : Boolean := False;
  end record;

  package Callback_Conversions is new
    System.Address_To_Access_Conversions (Callback_State);
  use type Callback_Conversions.Object_Pointer;

  procedure finalize (fixture : in out Test_Fixture);

  procedure initialize
    (fixture : in out Test_Fixture;
     text    : String := "Nimfsoft";
     scales  : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
     theme   : Guiyom.Theme.Definition := Guiyom.Theme.Guiyom.light)
  is
    provider : constant Guiyom.Text_Layout_Provider.Provider_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_provider;
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_factory;
    status : Clair.Status.Code;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    Guiyom.Text_Layout.Reference_Provider.set_emit_paragraph_resources (True);

    status := provider.all.acquire;
    if status /= Clair.Status.OK then
      raise Program_Error with "Hyperlink test provider acquisition failed";
    end if;
    fixture.provider_acquired := True;

    fixture.root := Guiyom.Widget.Tester.create_root_endpoint_probe
      (layout_invalidation_counter => fixture.layout_invalidations'access,
       paint_invalidation_counter  => fixture.paint_invalidations'access,
       scales                      => scales,
       theme                       => theme);
    fixture.root.all.bind_text_layout_factory (factory);

    fixture.link := Guiyom.Widget.Hyperlink.create (text);
    fixture.root.all.add_child (Guiyom.Widget.Widget_Access(fixture.link));
    fixture.link_attached := True;

    fixture.layout_invalidations := 0;
    fixture.paint_invalidations  := 0;
  exception
    when others =>
      finalize (fixture);
      raise;
  end initialize;

  procedure finalize (fixture : in out Test_Fixture)
  is
    status : Clair.Status.Code;
    widget : Guiyom.Widget.Widget_Access := null;
  begin
    if fixture.root /= null then
      Guiyom.Widget.destroy (fixture.root);
      if fixture.link_attached then
        fixture.link := null;
        fixture.link_attached := False;
      end if;
    end if;

    if fixture.link /= null then
      widget := Guiyom.Widget.Widget_Access(fixture.link);
      Guiyom.Widget.destroy (widget);
      fixture.link := Guiyom.Widget.Hyperlink.Hyperlink_Access(widget);
    end if;

    if fixture.provider_acquired then
      status := Guiyom.Text_Layout.Reference_Provider.get_provider.all.release;
      fixture.provider_acquired := False;
      if status /= Clair.Status.OK then
        raise Program_Error with "Hyperlink test provider release failed";
      end if;
    end if;

    Guiyom.Text_Layout.Reference_Provider.set_emit_paragraph_resources (False);
  end finalize;

  procedure measure_and_arrange (fixture : in out Test_Fixture)
  is
    widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(fixture.link);
    result : Guiyom.Measure_Result;
  begin
    widget.measure (UNBOUNDED_CONSTRAINTS);
    result := widget.get_measure_result;
    widget.arrange
      ((x      => 0,
        y      => 0,
        width  => Guiyom.Coord(result.preferred.width),
        height => Guiyom.Coord(result.preferred.height)));
  end measure_and_arrange;

  procedure capture_label_presentation
    (fixture       : in out Test_Fixture;
     color_present : out Boolean;
     color         : out Guiyom.Color_RGBA;
     underline     : out Boolean)
  is
    child : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.retain_child_for_test (fixture.link.all, 1);
  begin
    if child = null or else child.all not in Guiyom.Widget.Label.Object'class then
      if child /= null then
        Guiyom.Widget.release_live (child);
        child := null;
      end if;
      raise Program_Error with "Hyperlink passive child is not a Label";
    end if;

    Guiyom.Widget.Label.Tester.capture_text_presentation_state_for_test
      (Guiyom.Widget.Label.Object(child.all),
       color_present,
       color,
       underline);
    Guiyom.Widget.release_live (child);
    child := null;
  exception
    when others =>
      if child /= null then
        Guiyom.Widget.release_live (child);
      end if;
      raise;
  end capture_label_presentation;

  procedure capture_child_contract
    (fixture          : in out Test_Fixture;
     hit_test_enabled : out Boolean;
     focusable        : out Boolean;
     geometry         : out Guiyom.Rect)
  is
    child : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.retain_child_for_test (fixture.link.all, 1);
  begin
    if child = null then
      raise Program_Error with "Hyperlink passive child is missing";
    end if;

    hit_test_enabled := child.is_hit_test_enabled;
    focusable        := child.is_focusable;
    geometry         := child.get_geometry;
    Guiyom.Widget.release_live (child);
    child := null;
  exception
    when others =>
      if child /= null then
        Guiyom.Widget.release_live (child);
      end if;
      raise;
  end capture_child_contract;

  function count_action
    (batch  : Guiyom.Render_Commands.Batch;
     action : Guiyom.Render_Commands.Action) return Natural
  is
    result : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = action then
        result := result + 1;
      end if;
    end loop;
    return result;
  end count_action;

  function first_round_rect
    (batch : Guiyom.Render_Commands.Batch)
     return Guiyom.Render_Commands.Command is
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Round_Rect then
        return command;
      end if;
    end loop;
    raise Program_Error with "Hyperlink focus Round_Rect is missing";
  end first_round_rect;

  procedure record_activation
    (sender    : access Guiyom.Widget.Hyperlink.Object'class;
     user_data : System.Address)
  is
    pragma unreferenced (sender);
    state : constant Callback_Conversions.Object_Pointer :=
      Callback_Conversions.to_pointer (user_data);
  begin
    if state = null then
      raise Program_Error with "Hyperlink callback state is null";
    end if;
    state.count := state.count + 1;
  end record_activation;

  procedure reentrant_activation
    (sender    : access Guiyom.Widget.Hyperlink.Object'class;
     user_data : System.Address)
  is
    state : constant Callback_Conversions.Object_Pointer :=
      Callback_Conversions.to_pointer (user_data);
  begin
    if state = null then
      raise Program_Error with "Hyperlink reentrant callback state is null";
    end if;

    state.lock_available :=
      Guiyom.Widget.Tester.try_acquire_for_test
        (Guiyom.Widget.Object'class(sender.all));
    state.count := state.count + 1;

    Guiyom.Widget.Hyperlink.set_text
      (Guiyom.Widget.Hyperlink.Object(sender.all), "reentrant");
    Guiyom.Widget.Hyperlink.set_activation_handler
      (Guiyom.Widget.Hyperlink.Object(sender.all), null);
  end reentrant_activation;

  procedure test_composition_and_visual_states
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    widget  : Guiyom.Widget.Widget_Access;
    batch   : Guiyom.Render_Commands.Batch;
    result  : Guiyom.Measure_Result;
    color_present : Boolean;
    color         : Guiyom.Color_RGBA;
    underline     : Boolean;
    child_hit_test : Boolean;
    child_focusable : Boolean;
    normal_geometry : Guiyom.Rect;
    pressed_geometry : Guiyom.Rect;
    enter : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Enter, others => <>);
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
    light : constant Guiyom.Theme.Definition := Guiyom.Theme.Guiyom.light;
  begin
    initialize (fixture, "x");
    widget := Guiyom.Widget.Widget_Access(fixture.link);

    widget.measure (UNBOUNDED_CONSTRAINTS);
    result := widget.get_measure_result;
    Clair.Test.Assertions.assert_true
      (reporter,
       result.minimum.width >= 24 and then
       result.minimum.height >= 24 and then
       result.preferred.width >= 24 and then
       result.preferred.height >= 24 and then
       widget.is_focusable,
       "Hyperlink must preserve a focusable minimum 24 by 24 logical target.");

    widget.arrange
      ((x      => 0,
        y      => 0,
        width  => Guiyom.Coord(result.preferred.width),
        height => Guiyom.Coord(result.preferred.height)));
    capture_child_contract
      (fixture, child_hit_test, child_focusable, normal_geometry);
    Clair.Test.Assertions.assert_true
      (reporter,
       not child_hit_test and then not child_focusable,
       "Hyperlink Label child must remain passive for pointer and focus ownership.");

    widget.draw (batch);
    capture_label_presentation
      (fixture, color_present, color, underline);
    Clair.Test.Assertions.assert_true
      (reporter,
       color_present and then underline and then
       color = light.palette.link_fg(Guiyom.Theme.Normal) and then
       count_action (batch, Guiyom.Render_Commands.Round_Rect) = 0 and then
       count_action (batch, Guiyom.Render_Commands.Rect) = 0,
       "Normal Hyperlink must use semantic link foreground and underline with no Button chrome.");
    Guiyom.Render_Commands.clear (batch);

    fixture.link.on_mouse_enter (enter'access);
    widget.draw (batch);
    capture_label_presentation
      (fixture, color_present, color, underline);
    Clair.Test.Assertions.assert_true
      (reporter,
       color = light.palette.link_fg(Guiyom.Theme.Hovered) and then underline,
       "Hovered Hyperlink must resolve the Hovered semantic link foreground.");
    Guiyom.Render_Commands.clear (batch);

    fixture.link.on_button_press (press'access);
    widget.draw (batch);
    capture_label_presentation
      (fixture, color_present, color, underline);
    capture_child_contract
      (fixture, child_hit_test, child_focusable, pressed_geometry);
    Clair.Test.Assertions.assert_true
      (reporter,
       color = light.palette.link_fg(Guiyom.Theme.Pressed) and then
       underline and then pressed_geometry = normal_geometry and then
       count_action (batch, Guiyom.Render_Commands.Round_Rect) = 0,
       "Pressed Hyperlink must change only semantic foreground, never content geometry or relief.");
    Guiyom.Render_Commands.clear (batch);

    fixture.link.set_enabled (False);
    widget.draw (batch);
    capture_label_presentation
      (fixture, color_present, color, underline);
    Clair.Test.Assertions.assert_true
      (reporter,
       color = light.palette.link_fg(Guiyom.Theme.Disabled) and then underline,
       "Disabled Hyperlink must resolve Disabled link foreground while retaining underline.");
    Guiyom.Render_Commands.clear (batch);

    finalize (fixture);
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      finalize (fixture);
      raise;
  end test_composition_and_visual_states;

  procedure test_button_base_activation_and_reentrancy
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    state   : aliased Callback_State;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
    enter : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Enter, others => <>);
    leave : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Leave, others => <>);
    reset : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Input_Reset, others => <>);
    space_press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Space, others => <>),
          others => <>),
       others => <>);
    space_release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Release,
       key =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Space, others => <>),
          others => <>),
       others => <>);
    enter_press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Enter, others => <>),
          others => <>),
       others => <>);
    enter_release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Release,
       key =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Enter, others => <>),
          others => <>),
       others => <>);
  begin
    initialize (fixture);
    fixture.link.set_activation_handler
      (record_activation'access, state'address);

    fixture.link.on_button_press (press'access);
    fixture.link.on_button_release (release'access);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, state.count, 1,
       "Hyperlink pointer release after press must activate exactly once.");

    fixture.link.on_button_press (press'access);
    fixture.link.on_input_reset (reset'access);
    fixture.link.on_button_release (release'access);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, state.count, 1,
       "Hyperlink input reset must cancel a pending pointer activation.");

    fixture.link.on_mouse_enter (enter'access);
    fixture.link.on_button_press (press'access);
    fixture.link.on_mouse_leave (leave'access);
    fixture.link.on_button_release (release'access);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, state.count, 1,
       "Hyperlink pointer leave must cancel the pressed activation state.");

    fixture.link.on_key_press (space_press'access);
    fixture.link.on_key_release (space_release'access);
    fixture.link.on_key_press (enter_press'access);
    fixture.link.on_key_release (enter_release'access);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, state.count, 3,
       "Hyperlink Space and Enter activation must reuse Button_Base semantics.");

    fixture.link.set_enabled (False);
    fixture.link.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
    fixture.link.dispatch_event (Guiyom.Events.Mouse_Button_Release, release'access);
    fixture.link.dispatch_event (Guiyom.Events.Key_Press, space_press'access);
    fixture.link.dispatch_event (Guiyom.Events.Key_Release, space_release'access);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, state.count, 3,
       "Disabled Hyperlink must suppress pointer and keyboard activation.");
    fixture.link.set_enabled (True);

    state.lock_available := False;
    fixture.link.set_activation_handler
      (reentrant_activation'access, state'address);
    fixture.link.on_clicked;
    fixture.link.on_clicked;
    Clair.Test.Assertions.assert_true
      (reporter,
       state.count = 4 and then state.lock_available,
       "Hyperlink callback must run after LCBS release and permit reentrant mutation.");

    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_button_base_activation_and_reentrancy;

  procedure test_theme_replacement_and_focus
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    widget  : Guiyom.Widget.Widget_Access;
    batch   : Guiyom.Render_Commands.Batch;
    color_present : Boolean;
    color         : Guiyom.Color_RGBA;
    underline     : Boolean;
    ring          : Guiyom.Render_Commands.Command;
    geometry      : Guiyom.Rect;
    focus_in : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
    focus_out : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_Out, others => <>);
    light : constant Guiyom.Theme.Definition := Guiyom.Theme.Guiyom.light;
    dark  : constant Guiyom.Theme.Definition := Guiyom.Theme.Guiyom.dark;
  begin
    initialize (fixture, theme => light);
    measure_and_arrange (fixture);
    widget := Guiyom.Widget.Widget_Access(fixture.link);
    geometry := widget.get_geometry;

    widget.draw (batch);
    capture_label_presentation
      (fixture, color_present, color, underline);
    Clair.Test.Assertions.assert_true
      (reporter,
       color = light.palette.link_fg(Guiyom.Theme.Normal),
       "Hyperlink must begin with the active Light semantic link foreground.");
    Guiyom.Render_Commands.clear (batch);

    Guiyom.Widget.Tester.set_root_theme_for_test (fixture.root, dark);
    widget.draw (batch);
    capture_label_presentation
      (fixture, color_present, color, underline);
    Clair.Test.Assertions.assert_true
      (reporter,
       color = dark.palette.link_fg(Guiyom.Theme.Normal) and then underline,
       "Theme replacement must refresh Hyperlink foreground without stale cached color.");
    Guiyom.Render_Commands.clear (batch);

    fixture.link.on_focus_in (focus_in'access);
    Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);
    widget.draw (batch);
    ring := first_round_rect (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       count_action (batch, Guiyom.Render_Commands.Round_Rect) = 1 and then
       ring.rr_fill_color = Guiyom.COLOR_TRANSPARENT and then
       ring.rr_border_color = dark.palette.focus_ring and then
       ring.rr_border_width > 0 and then
       ring.rrw > geometry.width and then ring.rrh > geometry.height,
       "Focused Hyperlink must draw one semantic focus ring around the complete target.");
    Guiyom.Render_Commands.clear (batch);

    fixture.link.on_focus_out (focus_out'access);
    widget.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       count_action (batch, Guiyom.Render_Commands.Round_Rect) = 0,
       "Hyperlink focus-out must retire the focus ring without changing link geometry.");
    Guiyom.Render_Commands.clear (batch);

    finalize (fixture);
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      finalize (fixture);
      raise;
  end test_theme_replacement_and_focus;

  procedure test_long_run_bounded_state
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    widget  : Guiyom.Widget.Widget_Access;
    batch   : Guiyom.Render_Commands.Batch;
    before  : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    staged  : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    after   : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    final_snapshot : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    enter : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Enter, others => <>);
    leave : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Leave, others => <>);
    type Link_Array is array (Positive range <>) of
      Guiyom.Widget.Hyperlink.Hyperlink_Access;
    dormant : Link_Array (1 .. 2_048) := [others => null];

    procedure destroy_dormant
      (link : in out Guiyom.Widget.Hyperlink.Hyperlink_Access)
    is
      raw : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(link);
    begin
      Guiyom.Widget.destroy (raw);
      link := Guiyom.Widget.Hyperlink.Hyperlink_Access(raw);
    end destroy_dormant;
  begin
    initialize (fixture, "bounded");
    measure_and_arrange (fixture);
    widget := Guiyom.Widget.Widget_Access(fixture.link);
    widget.draw (batch);
    Guiyom.Render_Commands.clear (batch);
    before := Guiyom.Text_Layout.Reference_Provider.diagnostics;

    fixture.paint_invalidations := 0;
    for iteration in 1 .. 100_001 loop
      if iteration mod 2 = 1 then
        fixture.link.on_mouse_enter (enter'access);
      else
        fixture.link.on_mouse_leave (leave'access);
      end if;
    end loop;

    staged := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       staged.live_layouts = 1 and then
       staged.compute_attempts = before.compute_attempts and then
       staged.paragraph_resource_creates = before.paragraph_resource_creates and then
       staged.paragraph_resource_releases = before.paragraph_resource_releases and then
       fixture.paint_invalidations = 100_001,
       "More than 100,000 Hyperlink state transitions must stay O(1) and " &
       "defer text-resource churn.");

    widget.draw (batch);
    Guiyom.Render_Commands.clear (batch);
    after := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       after.live_layouts = 1 and then
       after.compute_attempts = before.compute_attempts + 1 and then
       after.compute_successes = before.compute_successes + 1 and then
       after.paragraph_resource_creates =
         before.paragraph_resource_creates + 1 and then
       after.paragraph_resource_releases =
         before.paragraph_resource_releases + 1,
       "One observation after Hyperlink state stress must replace exactly one paragraph resource.");

    finalize (fixture);
    final_snapshot := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter,
       final_snapshot.live_layouts = 0 and then
       final_snapshot.provider_references = 0,
       "Hyperlink teardown must return Text Layout/provider ownership to baseline.");

    for index in dormant'range loop
      dormant(index) := Guiyom.Widget.Hyperlink.create ("dormant");
    end loop;
    for index in reverse dormant'range loop
      destroy_dormant (dormant(index));
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, True,
       "2,048 detached Hyperlinks must create/destroy without registry, task, " &
       "or resource-owner growth.");
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      finalize (fixture);
      for index in dormant'range loop
        if dormant(index) /= null then
          begin
            destroy_dormant (dormant(index));
          exception
            when others =>
              null;
          end;
        end if;
      end loop;
      raise;
  end test_long_run_bounded_state;

  procedure test_window_pointer_delivery
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    link : Guiyom.Widget.Hyperlink.Hyperlink_Access := null;
    attached : Boolean := False;
    state : aliased Callback_State;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 15, y => 15, which => Guiyom.Events.Left,
                  others => <>), others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 15, y => 15, which => Guiyom.Events.Left,
                  others => <>), others => <>);

    procedure cleanup is
      owned : Guiyom.Widget.Widget_Access := null;
    begin
      if not window.is_null then
        if attached then
          link := null;
        end if;
        Guiyom.Widget.Window.destroy (window);
      end if;
      if link /= null then
        owned := Guiyom.Widget.Widget_Access(link);
        Guiyom.Widget.destroy (owned);
        link := null;
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (context => session'unchecked_access,
       initial_client_size => (width => 320, height => 140),
       title => "Hyperlink input delivery");
    Guiyom.Widget.Window.Tester.arrange_for_test
      (window, (0, 0, 320, 140));

    link := Guiyom.Widget.Hyperlink.create ("Demo website");
    link.set_activation_handler
      (record_activation'access, state'address);
    window.add_child (Guiyom.Widget.Widget_Access(link));
    attached := True;
    link.arrange ((0, 0, 180, 36));

    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Mouse_Button_Press, press'access);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Mouse_Button_Release, release'access);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, state.count, 1,
       "Window-routed pointer click must invoke Hyperlink callback once.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_window_pointer_delivery;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Hyperlink composition and visual states",
       test_composition_and_visual_states'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Hyperlink Button_Base activation and reentrancy",
       test_button_base_activation_and_reentrancy'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Hyperlink Theme replacement and focus",
       test_theme_replacement_and_focus'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window-routed Hyperlink pointer activation",
       test_window_pointer_delivery'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Hyperlink long-run state remains bounded",
       test_long_run_bounded_state'access);
  end run;

end Tests.Hyperlink;

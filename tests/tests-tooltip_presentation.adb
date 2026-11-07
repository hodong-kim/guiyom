-- ============================================================================
-- tests-tooltip_presentation.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom.Events;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Theme;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Presentation;
with Guiyom.Widget.Window.Tester;
with Interfaces;
with System;

package body Tests.Tooltip_Presentation is

  use type Guiyom.Coord;
  use type Guiyom.Rational_Scale;
  use type Interfaces.Integer_64;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Widget.Button.Button_Access;
  use type System.Address;

  procedure dispatch_motion
    (window : Guiyom.Widget.Window.Handle;
     x      : Guiyom.Coord;
     y      : Guiyom.Coord)
  is
    ev : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Motion,
       source => Guiyom.Events.Synthetic_Input,
       motion => (x => x, y => y),
       others => <>);
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Mouse_Motion, ev'access);
  end dispatch_motion;

  procedure dispatch_press
    (window : Guiyom.Widget.Window.Handle;
     x      : Guiyom.Coord;
     y      : Guiyom.Coord)
  is
    ev : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Press,
       source => Guiyom.Events.Synthetic_Input,
       button => (x => x, y => y, which => Guiyom.Events.Left, others => <>),
       others => <>);
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Mouse_Button_Press, ev'access);
  end dispatch_press;

  procedure dispatch_release
    (window : Guiyom.Widget.Window.Handle;
     x      : Guiyom.Coord;
     y      : Guiyom.Coord)
  is
    ev : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Release,
       source => Guiyom.Events.Synthetic_Input,
       button => (x => x, y => y, which => Guiyom.Events.Left, others => <>),
       others => <>);
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Mouse_Button_Release, ev'access);
  end dispatch_release;

  procedure dispatch_focus_in (window : Guiyom.Widget.Window.Handle)
  is
    ev : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Focus_In, ev'access);
  end dispatch_focus_in;

  procedure dispatch_focus_out (window : Guiyom.Widget.Window.Handle)
  is
    ev : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_Out, others => <>);
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Focus_Out, ev'access);
  end dispatch_focus_out;

  procedure dispatch_key_press (window : Guiyom.Widget.Window.Handle)
  is
    ev : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press, others => <>);
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Key_Press, ev'access);
  end dispatch_key_press;

  procedure dispatch_scale_change
    (window   : Guiyom.Widget.Window.Handle;
     sequence    : Guiyom.Window_Surface_Observation_Sequence;
     numerator   : Interfaces.Integer_32;
     denominator : Interfaces.Integer_32)
  is
    ev : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Window_Resize,
       resize =>
         (observation =>
            (source_generation => 0, rejected_show_revision => 0,
            sequence => sequence,
             display_scale_numerator => numerator,
             display_scale_denominator => denominator,
             text_scale_factor_numerator => 1,
             text_scale_factor_denominator => 1,
             logical_extent_available => True,
             logical_width => 320,
             logical_height => 240,
             physical_extent_available => True,
             physical_width =>
               Interfaces.Integer_64(320) * Interfaces.Integer_64(numerator) /
               Interfaces.Integer_64(denominator),
             physical_height =>
               Interfaces.Integer_64(240) * Interfaces.Integer_64(numerator) /
               Interfaces.Integer_64(denominator),
             presentation_available => True,
             applied_size_control_revision => 0)),
       others => <>);
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Window_Resize, ev'access);
  end dispatch_scale_change;

  procedure test_pointer_activation_reuse_and_transparency
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window  : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    source  : Guiyom.Widget.Button.Button_Access := null;
    source_widget : Guiyom.Widget.Widget_Access := null;
    initialized : Boolean := False;
    first_view : System.Address := System.NULL_ADDRESS;
    active : Boolean := False;
    tooltip_rect : Guiyom.Rect := (0, 0, 0, 0);

    procedure cleanup is
    begin
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      elsif source /= null then
        Guiyom.Widget.Button.destroy (source);
      end if;
      source := null;
      source_widget := null;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(240)),
                 title               => "Tooltip pointer");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 320, height => 240));
    window.set_visible (True);

    source := Guiyom.Widget.Button.create ("Disabled source");
    source_widget := Guiyom.Widget.Widget_Access(source);
    source.set_tooltip_text ("Disabled explanation");
    source.set_enabled (False);
    window.add_child (source_widget);
    source.arrange ((x => 20, y => 20, width => 100, height => 30));

    Clair.Test.Assertions.assert_true
      (reporter,
       source.is_visible and then source.is_hit_test_enabled and then
       Guiyom.Widget.Tester.tooltip_text_for_test (source.all) =
         "Disabled explanation",
       "Tooltip pointer source preflight must preserve visible hit-testable semantic state while disabled.");

    declare
      boundary_lease : Guiyom.Widget.Boundary_Lease;
      parent         : constant Guiyom.Widget.Widget_Access := source.get_parent_retained;
      target         : Guiyom.Widget.Widget_Access;
    begin
      Guiyom.Widget.Tester.begin_boundary_acquire_for_test
        (source.all, boundary_lease);
      target := Guiyom.Widget.Tester.lease_target_for_test (boundary_lease);
      Guiyom.Widget.Tester.abort_boundary_acquire_for_test (boundary_lease);
      Clair.Test.Assertions.assert_true
        (reporter,
         parent /= null and then target = parent,
         "attached Tooltip source must delegate its effective LCBS boundary to the Window root.");
      if parent /= null then
        Guiyom.Widget.release_live (parent);
      end if;
    exception
      when others =>
        Guiyom.Widget.Tester.abort_boundary_acquire_for_test (boundary_lease);
        if parent /= null then Guiyom.Widget.release_live (parent); end if;
        raise;
    end;

    dispatch_motion (window, 30, 30);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (window),
       "visible disabled pointer-opaque Widget must publish Tooltip presentation; refs=" &
         Natural'Image (Guiyom.Widget.Tester.active_reference_count_for_test (source.all)) &
         ", overlays=" & Natural'Image
           (Guiyom.Widget.Window.Tester.overlay_count_for_test (window)) &
         ", active_overlays=" & Natural'Image
           (Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window)) &
         ", view_null=" & Boolean'Image
           (Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window) =
              System.NULL_ADDRESS));
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_pointer_trigger_for_test (window),
       "disabled Widget Tooltip must be pointer-triggered.");
    Clair.Test.Assertions.assert_equal_address
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_source_address_for_test (window),
       source.all'address,
       "disabled Widget Tooltip must retain the exact pointer source.");
    Clair.Test.Assertions.assert_equal_string
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_text_for_test (window),
       "Disabled explanation",
       "disabled Widget Tooltip must snapshot the configured text.");

    first_view := Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       first_view /= System.NULL_ADDRESS and then
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 1 and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 1 and then
       Guiyom.Widget.Tester.active_reference_count_for_test (source.all) = 2,
       "pointer Tooltip must use one lazy overlay and one active-source retain in addition to hover retain.");

    dispatch_motion (window, 35, 25);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window) = first_view and then
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 1 and then
       Guiyom.Widget.Tester.active_reference_count_for_test (source.all) = 2,
       "same-source pointer motion must reuse the one Tooltip view without retain churn.");

    Guiyom.Widget.Window.Tester.capture_tooltip_geometry_for_test
      (window, active, tooltip_rect);
    Clair.Test.Assertions.assert_true
      (reporter,
       active and then tooltip_rect.width > 0 and then tooltip_rect.height > 0 and then
       tooltip_rect.x >= 0 and then tooltip_rect.y >= 0 and then
       tooltip_rect.x + tooltip_rect.width <= 320 and then
       tooltip_rect.y + tooltip_rect.height <= 240,
       "Tooltip geometry must remain completely inside the hosting Window.");

    -- A point inside the Tooltip rectangle but outside the source must route to
    -- the underlying root because the Tooltip overlay is pointer-transparent.
    dispatch_motion
      (window,
       tooltip_rect.x + tooltip_rect.width / 2,
       tooltip_rect.y + tooltip_rect.height / 2);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Tester.active_reference_count_for_test (source.all) = 0,
       "hit-test-disabled Tooltip overlay must not become pointer routing authority.");

    dispatch_motion (window, 30, 30);
    dispatch_press (window, 30, 30);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Window.Tester.tooltip_source_address_for_test (window) =
         System.NULL_ADDRESS,
       "pointer press must retire Tooltip before ordinary press routing continues.");
    dispatch_release (window, 30, 30);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test (source.all),
       1,
       "after ordinary pointer capture releases, only hover ownership may remain.");

    dispatch_motion (window, 31, 30);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window) = first_view and then
       Guiyom.Widget.Tester.active_reference_count_for_test (source.all) = 2,
       "same-source motion after retirement must reactivate the reusable Tooltip.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_pointer_activation_reuse_and_transparency;

  procedure test_focus_precedence_and_retirement
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window  : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    first   : Guiyom.Widget.Button.Button_Access := null;
    second  : Guiyom.Widget.Button.Button_Access := null;
    first_widget  : Guiyom.Widget.Widget_Access := null;
    second_widget : Guiyom.Widget.Widget_Access := null;
    initialized : Boolean := False;

    procedure cleanup is
    begin
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      else
        if first /= null then Guiyom.Widget.Button.destroy (first); end if;
        if second /= null then Guiyom.Widget.Button.destroy (second); end if;
      end if;
      first := null; second := null;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception when others => null; end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(240)),
                 title               => "Tooltip focus");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 320, height => 240));
    window.set_visible (True);

    first := Guiyom.Widget.Button.create ("First");
    second := Guiyom.Widget.Button.create ("Second");
    first_widget := Guiyom.Widget.Widget_Access(first);
    second_widget := Guiyom.Widget.Widget_Access(second);
    first.set_tooltip_text ("Focus explanation");
    second.set_tooltip_text ("Pointer explanation");
    window.add_child (first_widget);
    window.add_child (second_widget);
    first.arrange ((x => 20, y => 20, width => 100, height => 30));
    second.arrange ((x => 160, y => 20, width => 100, height => 30));

    dispatch_focus_in (window);
    window.request_widget_focus (first_widget);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       not Guiyom.Widget.Window.Tester.tooltip_pointer_trigger_for_test (window) and then
       Guiyom.Widget.Window.Tester.tooltip_source_address_for_test (window) =
         first.all'address,
       "focused Widget must publish keyboard-focus Tooltip when no pointer Tooltip owns precedence.");

    dispatch_motion (window, 170, 30);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Window.Tester.tooltip_pointer_trigger_for_test (window) and then
       Guiyom.Widget.Window.Tester.tooltip_source_address_for_test (window) =
         second.all'address,
       "pointer Tooltip must replace a focus-triggered Tooltip.");

    window.request_widget_focus (first_widget);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_pointer_trigger_for_test (window) and then
       Guiyom.Widget.Window.Tester.tooltip_source_address_for_test (window) =
         second.all'address,
       "focus changes must not displace an active pointer Tooltip.");

    dispatch_key_press (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.tooltip_active_for_test (window),
       "key press must retire the active Tooltip before key interaction continues.");

    window.request_widget_focus
      (first_widget, show_indicator => False);
    Clair.Test.Assertions.assert_true
      (reporter,
       first_widget.is_focused and then
       not first_widget.is_focus_visible and then
       not Guiyom.Widget.Window.Tester.tooltip_active_for_test (window),
       "Pointer-hidden semantic focus must not publish a keyboard-focus Tooltip.");

    window.request_widget_focus (first_widget);
    Clair.Test.Assertions.assert_true
      (reporter,
       first_widget.is_focus_visible and then
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       not Guiyom.Widget.Window.Tester.tooltip_pointer_trigger_for_test (window),
       "Keyboard-visible focus must publish the Window-owned focus Tooltip.");

    dispatch_focus_out (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.tooltip_active_for_test (window),
       "Window focus loss must retire Tooltip presentation.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_focus_precedence_and_retirement;

  procedure test_semantic_topology_and_theme_reconciliation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window  : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    source  : Guiyom.Widget.Button.Button_Access := null;
    source_widget : Guiyom.Widget.Widget_Access := null;
    initialized : Boolean := False;
    view_address : System.Address := System.NULL_ADDRESS;
    theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    detached : Boolean := False;

    procedure cleanup is
    begin
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if detached and then source /= null then Guiyom.Widget.Button.destroy (source); end if;
      source := null;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception when others => null; end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(240)),
                 title               => "Tooltip reconciliation");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 320, height => 240));
    window.set_visible (True);
    source := Guiyom.Widget.Button.create ("Source");
    source_widget := Guiyom.Widget.Widget_Access(source);
    source.set_tooltip_text ("initial");
    window.add_child (source_widget);
    source.arrange ((x => 20, y => 20, width => 100, height => 30));
    dispatch_motion (window, 30, 30);
    view_address := Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window),
       1,
       "initial Tooltip activation must own exactly one reusable overlay entry.");

    source.set_tooltip_text ("replacement");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window),
       1,
       "semantic Tooltip mutation must not remove the reusable overlay before reconciliation.");
    Guiyom.Widget.Window.Tester.reconcile_tooltip_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Window.Tester.tooltip_text_for_test (window) = "replacement" and then
       Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window) = view_address and then
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 1,
       "active Tooltip text replacement must reuse one private presentation Widget; active=" &
         Boolean'Image (Guiyom.Widget.Window.Tester.tooltip_active_for_test (window)) &
         ", text=" & Guiyom.Widget.Window.Tester.tooltip_text_for_test (window) &
         ", view_reused=" & Boolean'Image
           (Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window) = view_address) &
         ", overlays=" & Natural'Image
           (Guiyom.Widget.Window.Tester.overlay_count_for_test (window)) &
         ", refs=" & Natural'Image
           (Guiyom.Widget.Tester.active_reference_count_for_test (source.all)));

    theme.metrics.control_spacing := theme.metrics.control_spacing + Guiyom.Extent(1);
    window.set_theme (theme);
    Guiyom.Widget.Window.Tester.reconcile_tooltip_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window) = view_address,
       "Theme revision must remeasure active Tooltip without creating another view.");

    source.set_visible (False);
    Guiyom.Widget.Window.Tester.reconcile_tooltip_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.tooltip_active_for_test (window),
       "hidden active source must retire on the existing Window reconciliation path.");

    source.set_visible (True);
    source.arrange ((x => 20, y => 20, width => 100, height => 30));
    dispatch_motion (window, 30, 30);
    source.set_tooltip_text ("");
    Guiyom.Widget.Window.Tester.reconcile_tooltip_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window) = view_address,
       "removing active Tooltip text must retire presentation while retaining the one lazy view.");

    source.set_tooltip_text ("detach");
    dispatch_motion (window, 31, 30);
    window.remove_child (source_widget);
    detached := True;
    Guiyom.Widget.Window.Tester.reconcile_tooltip_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Tester.active_reference_count_for_test (source.all) = 1,
       "detaching an active source must retire Tooltip retain while preserving the independent hover retain until routing changes.");

    dispatch_motion (window, 300, 200);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test (source.all) = 0,
       "subsequent pointer routing must release the detached hover retain exactly once.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_semantic_topology_and_theme_reconciliation;

  procedure test_popup_suppression_and_construction_fault
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window  : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    source  : Guiyom.Widget.Button.Button_Access := null;
    popup   : Guiyom.Widget.Button.Button_Access := null;
    source_widget : Guiyom.Widget.Widget_Access := null;
    initialized : Boolean := False;

    procedure cleanup is
    begin
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if popup /= null then Guiyom.Widget.Button.destroy (popup); end if;
      source := null; popup := null;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception when others => null; end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(240)),
                 title               => "Tooltip popup");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 320, height => 240));
    window.set_visible (True);
    source := Guiyom.Widget.Button.create ("Source");
    source_widget := Guiyom.Widget.Widget_Access(source);
    source.set_tooltip_text ("tip");
    window.add_child (source_widget);
    source.arrange ((x => 20, y => 20, width => 100, height => 30));

    Guiyom.Widget.Window.Tester.fail_next_tooltip_construction_for_test (window);
    begin
      dispatch_motion (window, 30, 30);
      Clair.Test.Assertions.fail
        (reporter, "injected Tooltip construction fault must propagate.");
    exception
      when Storage_Error => null;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window) =
         System.NULL_ADDRESS and then
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 0 and then
       Guiyom.Widget.Tester.active_reference_count_for_test (source.all) = 1,
       "lazy Tooltip construction failure must leave no view, overlay, or active-source retain.");

    dispatch_motion (window, 31, 30);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (window),
       "same hover source must recover on the next processing opportunity after construction failure.");

    popup := Guiyom.Widget.Button.create ("Popup");
    Guiyom.Widget.Window.Presentation.show_popup
      (window,
       popup => Guiyom.Widget.Widget_Access(popup),
       x     => 120,
       y     => 80,
       owner => source_widget);
    popup := null;

    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.tooltip_active_for_test (window),
       "interactive popup publication must retire active Tooltip presentation.");

    Guiyom.Widget.Window.Presentation.hide_popup (window);
    dispatch_motion (window, 32, 30);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 1,
       "after popup retirement the same lazy Tooltip overlay must remain reusable.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_popup_suppression_and_construction_fault;

  procedure test_reparent_destroy_and_window_retirement
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    first_window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    second_window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    source : Guiyom.Widget.Button.Button_Access := null;
    source_widget : Guiyom.Widget.Widget_Access := null;
    initialized : Boolean := False;

    procedure cleanup is
    begin
      if not first_window.is_null then
        Guiyom.Widget.Window.destroy (first_window);
      end if;
      if not second_window.is_null then
        Guiyom.Widget.Window.destroy (second_window);
      elsif source /= null then
        Guiyom.Widget.Button.destroy (source);
      end if;
      source := null;
      source_widget := null;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    first_window := Guiyom.Widget.Window.create
                      (context             => session'unchecked_access,
                       initial_client_size =>
                         (width  => Guiyom.Extent(320),
                          height => Guiyom.Extent(240)),
                       title               => "Tooltip old root");
    second_window := Guiyom.Widget.Window.create
                       (context             => session'unchecked_access,
                        initial_client_size =>
                          (width  => Guiyom.Extent(320),
                           height => Guiyom.Extent(240)),
                        title               => "Tooltip new root");
    Guiyom.Widget.Window.Tester.arrange_for_test
      (first_window, (x => 0, y => 0, width => 320, height => 240));
    Guiyom.Widget.Window.Tester.arrange_for_test
      (second_window, (x => 0, y => 0, width => 320, height => 240));
    first_window.set_visible (True);
    second_window.set_visible (True);

    source := Guiyom.Widget.Button.create ("Movable");
    source_widget := Guiyom.Widget.Widget_Access(source);
    source.set_tooltip_text ("move me");
    first_window.add_child (source_widget);
    source.arrange ((x => 20, y => 20, width => 100, height => 30));
    dispatch_motion (first_window, 30, 30);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (first_window),
       "pre-reparent source must own an active Tooltip in the old Window.");

    second_window.add_child (source_widget);
    source.arrange ((x => 40, y => 40, width => 100, height => 30));
    Guiyom.Widget.Window.Tester.reconcile_tooltip_for_test (first_window);

    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.tooltip_active_for_test (first_window) and then
       Guiyom.Widget.Window.Tester.tooltip_source_address_for_test (first_window) =
         System.NULL_ADDRESS,
       "cross-Window reparent must retire the old Window Tooltip without nesting the new Window LCBS.");

    dispatch_motion (first_window, 300, 200);
    dispatch_motion (second_window, 50, 50);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (second_window) and then
       Guiyom.Widget.Window.Tester.tooltip_source_address_for_test (second_window) =
         source.all'address,
       "the reparented source must become eligible only through the new Window routing authority.");

    Guiyom.Widget.Button.destroy (source);
    source_widget := null;
    Guiyom.Widget.Window.Tester.reconcile_tooltip_for_test (second_window);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.tooltip_active_for_test (second_window) and then
       Guiyom.Widget.Window.Tester.tooltip_source_address_for_test (second_window) =
         System.NULL_ADDRESS,
       "destroying the active source must retire the Window-owned Tooltip retain from a stale boundary.");
    dispatch_motion (second_window, 300, 200);

    -- Recreate one active Tooltip and retire the whole Window. This exercises
    -- the persistent private overlay ownership path rather than merely a hidden
    -- inactive Tooltip state.
    source := Guiyom.Widget.Button.create ("Window owned");
    source_widget := Guiyom.Widget.Widget_Access(source);
    source.set_tooltip_text ("window retirement");
    first_window.add_child (source_widget);
    source.arrange ((x => 20, y => 20, width => 100, height => 30));
    dispatch_motion (first_window, 30, 30);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (first_window) and then
       Guiyom.Widget.Window.Tester.overlay_count_for_test (first_window) = 1,
       "Window retirement preflight must include one active Tooltip overlay.");

    Guiyom.Widget.Window.destroy (first_window);
    source := null;
    source_widget := null;
    Clair.Test.Assertions.assert_true
      (reporter,
       first_window.is_null,
       "Window retirement with an active Tooltip must complete without a parallel cleanup authority.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_reparent_destroy_and_window_retirement;

  procedure test_scale_change_reuses_view
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    source : Guiyom.Widget.Button.Button_Access := null;
    source_widget : Guiyom.Widget.Widget_Access := null;
    initialized : Boolean := False;
    view_address : System.Address := System.NULL_ADDRESS;
    scales : Guiyom.Scale_Set;

    procedure cleanup is
    begin
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      elsif source /= null then
        Guiyom.Widget.Button.destroy (source);
      end if;
      source := null;
      source_widget := null;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(240)),
                 title               => "Tooltip scale");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 320, height => 240));
    window.set_visible (True);
    source := Guiyom.Widget.Button.create ("Scale source");
    source_widget := Guiyom.Widget.Widget_Access(source);
    source.set_tooltip_text ("scale aware");
    window.add_child (source_widget);
    source.arrange ((x => 20, y => 20, width => 100, height => 30));
    dispatch_motion (window, 30, 30);
    view_address := Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window);

    dispatch_scale_change (window, 1, 2, 1);
    scales := source.get_scales;
    Guiyom.Widget.Window.Tester.reconcile_tooltip_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       scales.display_scale = (2, 1) and then
       Guiyom.Widget.Window.Tester.tooltip_active_for_test (window) and then
       Guiyom.Widget.Window.Tester.tooltip_view_address_for_test (window) = view_address and then
       Guiyom.Widget.Window.Tester.overlay_count_for_test (window) = 1,
       "Surface scale revision must remeasure the active Tooltip while reusing the single private view.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_scale_change_reuses_view;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tooltip pointer activation reuse transparency and press retirement",
       test_pointer_activation_reuse_and_transparency'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tooltip focus precedence key and Window retirement",
       test_focus_precedence_and_retirement'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tooltip semantic topology and Theme reconciliation",
       test_semantic_topology_and_theme_reconciliation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tooltip popup suppression and lazy construction fault rollback",
       test_popup_suppression_and_construction_fault'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tooltip reparent source destroy and Window retirement",
       test_reparent_destroy_and_window_retirement'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tooltip scale change reuses private presentation",
       test_scale_change_reuses_view'access);
  end run;

end Tests.Tooltip_Presentation;

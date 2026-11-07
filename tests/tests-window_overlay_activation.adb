-- ============================================================================
-- tests-window_overlay_activation.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom.Display.Reference_Provider;
with Guiyom.Events;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Session.Runtime_Fixture;
with Guiyom.Session.Tester;
with Guiyom.Text_Layout_Factory;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Presentation;
with Guiyom.Widget.Window.Tester;
with System;

package body Tests.Window_Overlay_Activation is

  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Widget.Button.Button_Access;
  use type Guiyom.Widget.Window.Presentation.Overlay_Id;
  use type Guiyom.Text_Layout_Factory.Factory_Access;

  type Measure_Rejecting_Popup is new Guiyom.Widget.Object with record
    was_bound : Boolean := False;
  end record;

  overriding procedure on_text_layout_factory_changed
    (self     : in out Measure_Rejecting_Popup;
     previous : Guiyom.Text_Layout_Factory.Factory_Access;
     current  : Guiyom.Text_Layout_Factory.Factory_Access);

  overriding function on_measure
    (self        : in out Measure_Rejecting_Popup;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result;

  type Measure_Rejecting_Popup_Access is
    access all Measure_Rejecting_Popup'class;

  overriding procedure on_text_layout_factory_changed
    (self     : in out Measure_Rejecting_Popup;
     previous : Guiyom.Text_Layout_Factory.Factory_Access;
     current  : Guiyom.Text_Layout_Factory.Factory_Access)
  is
    pragma unreferenced (previous);
  begin
    if current /= null then
      self.was_bound := True;
    end if;
  end on_text_layout_factory_changed;

  overriding function on_measure
    (self        : in out Measure_Rejecting_Popup;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    pragma unreferenced (self, constraints);
  begin
    return (raise Program_Error with "test popup rejected measurement");
  end on_measure;

  procedure dispatch_left_press
    (window : in out Guiyom.Widget.Window.Handle;
     x      : Guiyom.Coord;
     y      : Guiyom.Coord;
     source : Guiyom.Events.Event_Source :=
                Guiyom.Events.Synthetic_Input)
  is
    press : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Press,
       source => source,
       button => (x     => x,
                  y     => y,
                  which => Guiyom.Events.Left, others => <>),
       others => <>);
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Mouse_Button_Press, press'access);
  end dispatch_left_press;

  procedure initialize_focus_session
    (session             : in out Guiyom.Session.Context;
     session_initialized : in out Boolean) is
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    Guiyom.Display.Reference_Provider.set_active_focus_supported
      (Guiyom.Session.Tester.get_display_for_test (session).all, True);
  end initialize_focus_session;

  procedure cleanup_focus
    (session             : in out Guiyom.Session.Context;
     window              : in out Guiyom.Widget.Window.Handle;
     session_initialized : in out Boolean) is
  begin
    if not window.is_null then
      Guiyom.Widget.Window.destroy (window);
    end if;

    if session_initialized then
      Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      session_initialized := False;
    end if;
  end cleanup_focus;

  procedure clear_focus_commands (session : in out Guiyom.Session.Context) is
    discarded : constant Natural :=
      Guiyom.Session.Tester.drain_request_focus_count (session);
    pragma unreferenced (discarded);
  begin
    null;
  end clear_focus_commands;

  procedure assert_focus_request_count
    (reporter : in out Clair.Test.Reporter.Context;
     session  : in out Guiyom.Session.Context;
     expected : Natural;
     message  : String) is
  begin
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.drain_request_focus_count (session),
       expected,
       message);
  end assert_focus_request_count;

  procedure cleanup
    (session             : in out Guiyom.Session.Context;
     window              : in out Guiyom.Widget.Window.Handle;
     session_initialized : in out Boolean) is
  begin
    if not window.is_null then
      Guiyom.Widget.Window.destroy (window);
    end if;

    if session_initialized then
      Guiyom.Session.Runtime_Fixture.finalize (session);
      session_initialized := False;
    end if;
  end cleanup;

  procedure test_overlay_inside_press_does_not_request_focus
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    win     : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    popup   : Guiyom.Widget.Button.Button_Access := null;
    session_initialized : Boolean := False;
  begin
    initialize_focus_session (session, session_initialized);

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(320),
                 height => Guiyom.Extent(240)),
              title               => "Overlay Inside Press");
    popup := Guiyom.Widget.Button.create ("Popup");
    popup.arrange ((x => 0, y => 0, width => 100, height => 40));

    Guiyom.Widget.Window.Presentation.show_popup (win, popup => Guiyom.Widget.Widget_Access(popup),
       x     => 10,
       y     => 10);

    clear_focus_commands (session);

    dispatch_left_press (win, 20, 20, Guiyom.Events.Native_Input);

    assert_focus_request_count
      (reporter, session, 0,
       "Mouse press routed to popup overlay must not request native focus.");

    cleanup_focus (session, win, session_initialized);
  exception
    when others =>
      cleanup_focus (session, win, session_initialized);
      raise;
  end test_overlay_inside_press_does_not_request_focus;

  procedure test_overlay_dismiss_press_does_not_request_focus
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    win     : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    popup   : Guiyom.Widget.Button.Button_Access := null;
    session_initialized : Boolean := False;
  begin
    initialize_focus_session (session, session_initialized);

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(320),
                 height => Guiyom.Extent(240)),
              title               => "Overlay Dismiss Press");
    popup := Guiyom.Widget.Button.create ("Popup");
    popup.arrange ((x => 0, y => 0, width => 100, height => 40));

    Guiyom.Widget.Window.Presentation.show_popup (win, popup => Guiyom.Widget.Widget_Access(popup),
       x     => 10,
       y     => 10);

    clear_focus_commands (session);

    dispatch_left_press (win, 250, 200);

    assert_focus_request_count
      (reporter, session, 0,
       "Mouse press that dismisses popup overlay must not request native focus.");

    cleanup_focus (session, win, session_initialized);
  exception
    when others =>
      cleanup_focus (session, win, session_initialized);
      raise;
  end test_overlay_dismiss_press_does_not_request_focus;

  procedure test_plain_window_press_requests_focus
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    win     : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
  begin
    initialize_focus_session (session, session_initialized);

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(320),
                 height => Guiyom.Extent(240)),
              title               => "Plain Window Press");

    declare
      focus_out : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Focus_Out, others => <>);
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (win, Guiyom.Events.Focus_Out, focus_out'access);
    end;
    clear_focus_commands (session);

    dispatch_left_press (win, 20, 20, Guiyom.Events.Native_Input);

    assert_focus_request_count
      (reporter, session, 1,
       "Mouse press on a plain unfocused window must request native focus.");

    cleanup_focus (session, win, session_initialized);
  exception
    when others =>
      cleanup_focus (session, win, session_initialized);
      raise;
  end test_plain_window_press_requests_focus;

  procedure test_no_activate_synthetic_press_does_not_request_focus
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    win     : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
  begin
    initialize_focus_session (session, session_initialized);

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(320),
                 height => Guiyom.Extent(240)),
              title               => "No Activate Synthetic Press");

    win.set_activation_mode (Guiyom.No_Activate);

    clear_focus_commands (session);

    dispatch_left_press (win, 20, 20);

    assert_focus_request_count
      (reporter, session, 0,
       "Synthetic mouse press on a No_Activate window must not request native focus.");

    cleanup_focus (session, win, session_initialized);
  exception
    when others =>
      cleanup_focus (session, win, session_initialized);
      raise;
  end test_no_activate_synthetic_press_does_not_request_focus;

  function widget_address (widget : Guiyom.Widget.Widget_Access)
  return System.Address is
  begin
    if widget = null then
      return System.NULL_ADDRESS;
    end if;

    return widget.all'address;
  end widget_address;

  procedure test_popup_overlay_removal_clears_popup_references
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    win     : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    owner   : Guiyom.Widget.Button.Button_Access := null;
    popup   : Guiyom.Widget.Button.Button_Access := null;
    id      : Guiyom.Widget.Window.Presentation.Overlay_Id :=
                Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
    session_initialized : Boolean := False;
  begin
    Guiyom.Session.Runtime_Fixture.initialize (session);
    session_initialized := True;

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(320),
                 height => Guiyom.Extent(240)),
              title               => "Popup Overlay Reference Cleanup");

    owner := Guiyom.Widget.Button.create ("Owner");
    popup := Guiyom.Widget.Button.create ("Popup");
    owner.arrange ((x => 0, y => 0, width => 100, height => 40));
    popup.arrange ((x => 0, y => 0, width => 100, height => 40));

    Guiyom.Widget.Window.Presentation.show_popup (win, popup => Guiyom.Widget.Widget_Access(popup),
       x     => 10,
       y     => 10,
       owner => Guiyom.Widget.Widget_Access(owner));

    id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (win);

    Clair.Test.Assertions.assert_equal_address
      (reporter,
       widget_address
         (Guiyom.Widget.Window.Tester.popup_owner_for_test (win)),
       owner.all'address,
       "Showing a popup overlay must record its owner.");

    Clair.Test.Assertions.assert_positive
      (reporter,
       Integer(id),
       "Showing a popup overlay must allocate an overlay id.");

    Guiyom.Widget.Window.Presentation.remove_overlay (win, id);

    Clair.Test.Assertions.assert_equal_address
      (reporter,
       widget_address
         (Guiyom.Widget.Window.Tester.popup_owner_for_test (win)),
       System.NULL_ADDRESS,
       "Removing a popup overlay must clear the popup owner reference.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Natural(Guiyom.Widget.Window.Tester.popup_overlay_id_for_test
                  (win)),
       Natural(Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID),
       "Removing a popup overlay must clear the popup overlay id.");

    Guiyom.Widget.Button.destroy (owner);

    cleanup (session, win, session_initialized);
  exception
    when others =>
      if owner /= null then
        Guiyom.Widget.Button.destroy (owner);
      end if;

      cleanup (session, win, session_initialized);
      raise;
  end test_popup_overlay_removal_clears_popup_references;

  procedure test_failed_popup_staging_preserves_current_popup
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session               : aliased Guiyom.Session.Context;
    win                   : Guiyom.Widget.Window.Handle
                          := Guiyom.Widget.Window.NULL_HANDLE;
    current_popup         : Guiyom.Widget.Button.Button_Access := null;
    rejected_popup        : Measure_Rejecting_Popup_Access := null;
    rejected_widget       : Guiyom.Widget.Widget_Access := null;
    current_id            : Guiyom.Widget.Window.Presentation.Overlay_Id;
    measurement_rejected  : Boolean := False;
    session_initialized   : Boolean := False;
  begin
    Guiyom.Session.Runtime_Fixture.initialize (session);
    session_initialized := True;

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(320),
                 height => Guiyom.Extent(240)),
              title               => "Staged Popup Measurement Rollback");

    current_popup := Guiyom.Widget.Button.create ("Current");
    Guiyom.Widget.Window.Presentation.show_popup (win, popup => Guiyom.Widget.Widget_Access(current_popup),
       x     => 10,
       y     => 10);

    current_id :=
      Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (win);
    rejected_popup  := new Measure_Rejecting_Popup;
    rejected_widget := Guiyom.Widget.Widget_Access(rejected_popup);

    begin
      Guiyom.Widget.Window.Presentation.show_popup (win, popup => rejected_widget, x => 20, y => 20);
      rejected_widget := null;
      rejected_popup  := null;
    exception
      when Program_Error =>
        measurement_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       measurement_rejected,
       "The staged popup must reject measurement.");

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected_popup /= null and then rejected_popup.was_bound,
       "Popup staging must bind inherited typography before measurement.");

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected_widget = null or else rejected_widget.get_parent = null,
       "Failed popup staging must roll back popup attachment.");

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected_widget = null or else
         rejected_widget.get_text_layout_factory = null,
       "Failed popup staging must roll back typography binding.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Natural
         (Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (win)),
       Natural(current_id),
       "Failed popup staging must preserve the current popup id.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (win),
       1,
       "Failed popup staging must preserve the current active popup.");

    if rejected_widget /= null then
      Guiyom.Widget.destroy (rejected_widget);
    end if;

    cleanup (session, win, session_initialized);
  exception
    when others =>
      if rejected_widget /= null then
        Guiyom.Widget.destroy (rejected_widget);
      end if;

      cleanup (session, win, session_initialized);
      raise;
  end test_failed_popup_staging_preserves_current_popup;

  procedure test_post_publication_cleanup_failure_is_not_ambiguous
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    win     : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    old_finalize_count : aliased Natural := 0;
    old_reclaim_count  : aliased Natural := 0;
    old_widget : Guiyom.Widget.Widget_Access := null;
    replacement_owner : Guiyom.Widget.Button.Button_Access := null;
    replacement_popup : Guiyom.Widget.Button.Button_Access := null;
    replacement_widget : Guiyom.Widget.Widget_Access := null;
    old_id : Guiyom.Widget.Window.Presentation.Overlay_Id :=
      Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
    replacement_published : Boolean := False;
    published_failure     : Boolean := False;
    session_initialized   : Boolean := False;

    procedure cleanup_test_widgets is
    begin
      if not win.is_null and then replacement_published then
        Guiyom.Widget.Window.Presentation.hide_popup (win);
        replacement_published := False;
        replacement_widget    := null;
        replacement_popup     := null;
      end if;

      if replacement_widget /= null then
        Guiyom.Widget.destroy (replacement_widget);
        replacement_popup := null;
      end if;

      if old_widget /= null then
        -- The injected finalizer fails only after the base finalization NVI
        -- commits logical destruction.  Re-entering destroy therefore
        -- performs the remaining physical reclamation without dispatching it
        -- again.
        Guiyom.Widget.destroy (old_widget);
      end if;

      if replacement_owner /= null then
        Guiyom.Widget.Button.destroy (replacement_owner);
      end if;
    end cleanup_test_widgets;
  begin
    Guiyom.Session.Runtime_Fixture.initialize (session);
    session_initialized := True;

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(320),
                 height => Guiyom.Extent(240)),
              title               => "Post-Publication Popup Cleanup Failure");

    old_widget :=
      Guiyom.Widget.Tester.create_finalize_rejecting_reclaim_probe
        (old_finalize_count'access, old_reclaim_count'access);
    Guiyom.Widget.Window.Presentation.show_popup (win, popup => old_widget, x => 10, y => 10);
    old_widget := null;

    old_id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (win);

    replacement_owner  := Guiyom.Widget.Button.create ("Replacement Owner");
    replacement_popup  := Guiyom.Widget.Button.create ("Replacement Popup");
    replacement_widget := Guiyom.Widget.Widget_Access(replacement_popup);

    begin
      Guiyom.Widget.Window.Presentation.show_popup (win, popup => replacement_widget,
         x     => 20,
         y     => 20,
         owner => Guiyom.Widget.Widget_Access(replacement_owner));

      replacement_published := True;
      replacement_widget    := null;
      replacement_popup     := null;
    exception
      when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
        published_failure := True;
    end;

    if Guiyom.Widget.Window.Tester.popup_owner_for_test (win) =
         Guiyom.Widget.Widget_Access(replacement_owner)
    then
      replacement_published := True;
    end if;

    Clair.Test.Assertions.assert_true
      (reporter,
       published_failure,
       "Post-publication cleanup failure must report transferred ownership.");

    Clair.Test.Assertions.assert_true
      (reporter,
       old_id /= Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID,
       "Post-publication failure probe requires an initial popup identity.");

    Clair.Test.Assertions.assert_false
      (reporter,
       published_failure and then not replacement_published,
       "Popup_Published_Failure must mean the replacement popup ownership "
       & "was transferred.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       old_finalize_count,
       1,
       "Injected old-popup cleanup must finalize exactly once.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       old_reclaim_count,
       0,
       "Failed old-popup cleanup must not reclaim storage before retry.");

    cleanup_test_widgets;
    cleanup (session, win, session_initialized);
  exception
    when others =>
      begin
        cleanup_test_widgets;
      exception
        when others =>
          null;
      end;

      cleanup (session, win, session_initialized);
      raise;
  end test_post_publication_cleanup_failure_is_not_ambiguous;

  procedure test_failed_old_popup_is_reclaimed_by_window_teardown
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    win     : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    finalize_count : aliased Natural := 0;
    reclaim_count  : aliased Natural := 0;
    published_failure   : Boolean := False;
    session_initialized : Boolean := False;

    procedure exercise_failure
    is
      old_widget : Guiyom.Widget.Widget_Access := null;
      replacement_widget : Guiyom.Widget.Widget_Access := null;
    begin
      old_widget :=
        Guiyom.Widget.Tester.create_finalize_rejecting_reclaim_probe
          (finalize_count'access, reclaim_count'access);
      Guiyom.Widget.Window.Presentation.show_popup (win, popup => old_widget, x => 10, y => 10);

      replacement_widget := Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Button.create ("Replacement"));

      begin
        Guiyom.Widget.Window.Presentation.show_popup (win, popup => replacement_widget, x => 20, y => 20);
      exception
        when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
          published_failure := True;
      end;

      Clair.Test.Assertions.assert_true
        (reporter,
         published_failure,
         "Old-popup cleanup failure must occur after replacement publication.");
      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         finalize_count,
         1,
         "Failed old popup must complete one logical finalization attempt.");
      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         reclaim_count,
         0,
         "Failed old-popup cleanup must retain storage before Window " &
         "teardown.");

      -- Both access values intentionally leave scope here.  The replacement
      -- belongs to Window after Popup_Published_Failure, and the failed old
      -- popup must remain owned by Window without depending on a caller alias.
    end exercise_failure;
  begin
    Guiyom.Session.Runtime_Fixture.initialize (session);
    session_initialized := True;

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(320),
                 height => Guiyom.Extent(240)),
              title               => "Failed Old Popup Reclaim Ownership");

    exercise_failure;

    cleanup (session, win, session_initialized);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       reclaim_count,
       1,
       "Window teardown must reclaim a failed old popup without caller " &
       "aliases.");
  exception
    when others =>

      cleanup (session, win, session_initialized);
      raise;
  end test_failed_old_popup_is_reclaimed_by_window_teardown;

  procedure test_bounded_popup_chain_replacement
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    win     : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    owner   : Guiyom.Widget.Button.Button_Access := null;
    root_hold : Guiyom.Widget.Widget_Access := null;
    parent_hold : Guiyom.Widget.Widget_Access := null;
    old_child_hold : Guiyom.Widget.Widget_Access := null;
    old_grandchild_hold : Guiyom.Widget.Widget_Access := null;
    current_child : Guiyom.Widget.Widget_Access := null;
    root_id : Guiyom.Widget.Window.Presentation.Overlay_Id :=
      Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
    state : Guiyom.Widget.Window.Presentation.Popup_Publication_State;
    session_initialized : Boolean := False;

    procedure release_hold (value : in out Guiyom.Widget.Widget_Access) is
    begin
      if value /= null then
        Guiyom.Widget.release_live (value);
        value := null;
      end if;
    end release_hold;

    procedure cleanup_local is
    begin
      release_hold (current_child);
      release_hold (old_grandchild_hold);
      release_hold (old_child_hold);
      release_hold (parent_hold);
      release_hold (root_hold);
      if owner /= null then
        Guiyom.Widget.Button.destroy (owner);
      end if;
      cleanup (session, win, session_initialized);
    exception
      when others =>
        null;
    end cleanup_local;
  begin
    Guiyom.Session.Runtime_Fixture.initialize (session);
    session_initialized := True;
    win := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 640, height => 480),
       title               => "Bounded Popup Chain");
    owner := Guiyom.Widget.Button.create ("Owner");
    owner.arrange ((x => 0, y => 0, width => 120, height => 40));

    declare
      root_widget : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("Root"));
    begin
      begin
        Guiyom.Widget.Window.Presentation.show_popup
          (win, root_widget, 10, 10, Guiyom.Widget.Widget_Access(owner));
      exception
        when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
          raise;
        when others =>
          Guiyom.Widget.destroy (root_widget);
          raise;
      end;
    end;

    Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
      (win, Guiyom.Widget.Widget_Access(owner), root_hold, state);
    root_id := Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (win);

    Clair.Test.Assertions.assert_true
      (reporter,
       root_hold /= null and then state.is_current_owner and then
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (win) = 1 and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (win) = 1,
       "Root popup publication must establish one-node chain authority.");

    declare
      child_widget : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("Child"));
    begin
      begin
        Guiyom.Widget.Window.Presentation.show_child_popup
          (win, root_hold, child_widget, 140, 10);
      exception
        when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
          raise;
        when others =>
          Guiyom.Widget.destroy (child_widget);
          raise;
      end;
    end;
    Guiyom.Widget.Window.Presentation.retain_child_popup
      (win, root_hold, old_child_hold);

    declare
      grandchild_widget : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("Grandchild"));
    begin
      begin
        Guiyom.Widget.Window.Presentation.show_child_popup
          (win, old_child_hold, grandchild_widget, 270, 10);
      exception
        when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
          raise;
        when others =>
          Guiyom.Widget.destroy (grandchild_widget);
          raise;
      end;
    end;
    Guiyom.Widget.Window.Presentation.retain_child_popup
      (win, old_child_hold, old_grandchild_hold);

    Clair.Test.Assertions.assert_true
      (reporter,
       old_grandchild_hold /= null and then
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (win) = 3 and then
       Guiyom.Widget.Window.Tester.popup_overlay_id_at_depth_for_test (win, 1) =
         root_id and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (win) = 3,
       "Child publication must preserve root/ancestor nodes and extend the active chain.");

    declare
      replacement : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("Replacement Child"));
    begin
      begin
        Guiyom.Widget.Window.Presentation.show_child_popup
          (win, root_hold, replacement, 140, 80);
      exception
        when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
          raise;
        when others =>
          Guiyom.Widget.destroy (replacement);
          raise;
      end;
    end;
    Guiyom.Widget.Window.Presentation.retain_child_popup
      (win, root_hold, current_child);

    Clair.Test.Assertions.assert_true
      (reporter,
       current_child /= null and then
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (win) = 2 and then
       Guiyom.Widget.Window.Tester.popup_overlay_id_at_depth_for_test (win, 1) =
         root_id and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (win) = 2,
       "Replacing a child at depth two must preserve the root and retire only the old descendant suffix.");

    declare
      stale_candidate : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("Stale Child"));
      rejected : Boolean := False;
    begin
      begin
        Guiyom.Widget.Window.Presentation.show_child_popup
          (win, old_child_hold, stale_candidate, 270, 80);
      exception
        when Program_Error =>
          rejected := True;
      end;

      Clair.Test.Assertions.assert_true
        (reporter,
         rejected and then stale_candidate /= null and then
         stale_candidate.get_parent = null and then
         Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (win) = 2 and then
         Guiyom.Widget.Window.Tester.active_overlay_count_for_test (win) = 2,
         "A stale retired parent must reject child publication without mutating the newer chain.");
      Guiyom.Widget.destroy (stale_candidate);
    end;

    declare
      preserved_child_id : constant
        Guiyom.Widget.Window.Presentation.Overlay_Id :=
          Guiyom.Widget.Window.Tester.popup_overlay_id_at_depth_for_test
            (win, 2);
      exhausted_candidate : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access
          (Guiyom.Widget.Button.create ("Exhausted Child"));
      rejected : Boolean := False;
    begin
      Guiyom.Widget.Window.Tester.set_next_overlay_id_for_test
        (win, Guiyom.Widget.Window.Presentation.Overlay_Id'last);
      begin
        Guiyom.Widget.Window.Presentation.show_child_popup
          (win, root_hold, exhausted_candidate, 180, 90);
      exception
        when Program_Error =>
          rejected := True;
      end;

      Clair.Test.Assertions.assert_true
        (reporter,
         rejected and then exhausted_candidate /= null and then
         exhausted_candidate.get_parent = null and then
         Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (win) = 2 and then
         Guiyom.Widget.Window.Tester.popup_overlay_id_at_depth_for_test (win, 1) =
           root_id and then
         Guiyom.Widget.Window.Tester.popup_overlay_id_at_depth_for_test (win, 2) =
           preserved_child_id,
         "Child popup id exhaustion must fail before candidate ownership and preserve the complete authoritative ancestor chain.");

      Guiyom.Widget.Window.Tester.set_next_overlay_id_for_test
        (win,
         Guiyom.Widget.Window.Presentation.Overlay_Id'succ
           (preserved_child_id));
      Guiyom.Widget.destroy (exhausted_candidate);
    end;

    -- A new root publication retires the whole old chain, not merely its leaf.
    release_hold (current_child);
    declare
      replacement_root : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access
          (Guiyom.Widget.Button.create ("Replacement Root"));
      new_root_hold : Guiyom.Widget.Widget_Access := null;
      new_root_id : Guiyom.Widget.Window.Presentation.Overlay_Id :=
        Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
      stale_rejected : Boolean := False;
      stale_candidate : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access
          (Guiyom.Widget.Button.create ("Stale Root Child"));
    begin
      begin
        Guiyom.Widget.Window.Presentation.show_popup
          (win,
           replacement_root,
           20,
           120,
           Guiyom.Widget.Widget_Access(owner));
      exception
        when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
          raise;
        when others =>
          Guiyom.Widget.destroy (replacement_root);
          raise;
      end;

      Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
        (win, Guiyom.Widget.Widget_Access(owner), new_root_hold, state);
      new_root_id :=
        Guiyom.Widget.Window.Tester.popup_overlay_id_at_depth_for_test (win, 1);

      Clair.Test.Assertions.assert_true
        (reporter,
         new_root_hold /= null and then new_root_id /= root_id and then
         Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (win) = 1 and then
         Guiyom.Widget.Window.Tester.active_overlay_count_for_test (win) = 1,
         "Publishing a new root must retire the complete prior cascade and establish one new root node.");

      for iteration in 1 .. 1_000 loop
        stale_rejected := False;
        begin
          Guiyom.Widget.Window.Presentation.show_child_popup
            (win, root_hold, stale_candidate, 160, 120);
        exception
          when Program_Error =>
            stale_rejected := True;
        end;

        if not stale_rejected or else stale_candidate.get_parent /= null or else
           Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (win) /= 1 or else
           Guiyom.Widget.Window.Tester.popup_overlay_id_at_depth_for_test (win, 1) /=
             new_root_id
        then
          raise Program_Error with
            "stale popup-chain publication changed newer root authority";
        end if;
      end loop;

      Clair.Test.Assertions.assert_true
        (reporter,
         stale_rejected and then stale_candidate /= null and then
         stale_candidate.get_parent = null and then
         Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (win) = 1 and then
         Guiyom.Widget.Window.Tester.popup_overlay_id_at_depth_for_test (win, 1) =
           new_root_id,
         "Repeated stale publication from an old retained root must never mutate newer chain authority.");

      Guiyom.Widget.destroy (stale_candidate);
      release_hold (root_hold);
      root_hold := new_root_hold;
      new_root_hold := null;
      root_id := new_root_id;
    exception
      when others =>
        if new_root_hold /= null then
          Guiyom.Widget.release_live (new_root_hold);
        end if;
        if stale_candidate /= null then
          Guiyom.Widget.destroy (stale_candidate);
        end if;
        raise;
    end;

    -- Build to the exact configured active depth. Each next parent is retained
    -- independently before the previous temporary parent hold is released.
    parent_hold := root_hold;
    root_hold := null;
    for depth in 2 .. Guiyom.Widget.Window.Presentation.MAX_POPUP_CHAIN_DEPTH loop
      declare
        candidate : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access
            (Guiyom.Widget.Button.create ("Depth" & Positive'image (depth)));
        next_parent : Guiyom.Widget.Widget_Access := null;
      begin
        begin
          Guiyom.Widget.Window.Presentation.show_child_popup
            (win, parent_hold, candidate, Guiyom.Coord(depth * 20), 120);
        exception
          when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
            raise;
          when others =>
            Guiyom.Widget.destroy (candidate);
            raise;
        end;
        Guiyom.Widget.Window.Presentation.retain_child_popup
          (win, parent_hold, next_parent);
        release_hold (parent_hold);
        parent_hold := next_parent;
      end;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (win) =
         Guiyom.Widget.Window.Presentation.MAX_POPUP_CHAIN_DEPTH and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (win) =
         Guiyom.Widget.Window.Presentation.MAX_POPUP_CHAIN_DEPTH,
       "Popup chain must admit exactly the configured maximum active depth.");

    declare
      over_depth : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("Over Depth"));
      rejected : Boolean := False;
    begin
      begin
        Guiyom.Widget.Window.Presentation.show_child_popup
          (win, parent_hold, over_depth, 400, 120);
      exception
        when Constraint_Error =>
          rejected := True;
      end;

      Clair.Test.Assertions.assert_true
        (reporter,
         rejected and then over_depth /= null and then
         over_depth.get_parent = null and then
         Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (win) =
           Guiyom.Widget.Window.Presentation.MAX_POPUP_CHAIN_DEPTH and then
         Guiyom.Widget.Window.Tester.active_overlay_count_for_test (win) =
           Guiyom.Widget.Window.Presentation.MAX_POPUP_CHAIN_DEPTH,
         "One-past popup depth must fail before candidate ownership or ancestor authority changes.");
      Guiyom.Widget.destroy (over_depth);
    end;

    dispatch_left_press (win, 630, 470);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (win) = 0 and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (win) = 0 and then
       Guiyom.Widget.Window.Tester.popup_owner_for_test (win) = null,
       "Outside press must retire the complete active popup chain.");

    release_hold (parent_hold);
    release_hold (old_grandchild_hold);
    release_hold (old_child_hold);
    release_hold (root_hold);
    Guiyom.Widget.Button.destroy (owner);
    cleanup (session, win, session_initialized);
  exception
    when others =>
      cleanup_local;
      raise;
  end test_bounded_popup_chain_replacement;

  procedure test_popup_chain_window_teardown_exactly_once
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    win     : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    owner   : Guiyom.Widget.Button.Button_Access := null;
    root_hold  : Guiyom.Widget.Widget_Access := null;
    child_hold : Guiyom.Widget.Widget_Access := null;
    state : Guiyom.Widget.Window.Presentation.Popup_Publication_State;
    root_finalize  : aliased Natural := 0;
    root_reclaim   : aliased Natural := 0;
    child_finalize : aliased Natural := 0;
    child_reclaim  : aliased Natural := 0;
    leaf_finalize  : aliased Natural := 0;
    leaf_reclaim   : aliased Natural := 0;
    session_initialized : Boolean := False;

    procedure release_hold (value : in out Guiyom.Widget.Widget_Access) is
    begin
      if value /= null then
        Guiyom.Widget.release_live (value);
        value := null;
      end if;
    end release_hold;

    procedure cleanup_local is
    begin
      if child_hold /= null then
        Guiyom.Widget.release_live (child_hold);
        child_hold := null;
      end if;
      if root_hold /= null then
        Guiyom.Widget.release_live (root_hold);
        root_hold := null;
      end if;
      if owner /= null then
        Guiyom.Widget.Button.destroy (owner);
      end if;
      cleanup (session, win, session_initialized);
    exception
      when others =>
        null;
    end cleanup_local;
  begin
    Guiyom.Session.Runtime_Fixture.initialize (session);
    session_initialized := True;
    win := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 320, height => 240),
       title               => "Popup Chain Window Teardown");
    owner := Guiyom.Widget.Button.create ("Owner");

    declare
      root : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Tester.create_reclaim_probe
          (root_finalize'access, root_reclaim'access);
    begin
      begin
        Guiyom.Widget.Window.Presentation.show_popup
          (win, root, 10, 10, Guiyom.Widget.Widget_Access(owner));
      exception
        when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
          raise;
        when others =>
          Guiyom.Widget.destroy (root);
          raise;
      end;
    end;
    Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
      (win, Guiyom.Widget.Widget_Access(owner), root_hold, state);

    declare
      child : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Tester.create_reclaim_probe
          (child_finalize'access, child_reclaim'access);
    begin
      begin
        Guiyom.Widget.Window.Presentation.show_child_popup
          (win, root_hold, child, 80, 10);
      exception
        when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
          raise;
        when others =>
          Guiyom.Widget.destroy (child);
          raise;
      end;
    end;
    Guiyom.Widget.Window.Presentation.retain_child_popup
      (win, root_hold, child_hold);

    declare
      leaf : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Tester.create_reclaim_probe
          (leaf_finalize'access, leaf_reclaim'access);
    begin
      begin
        Guiyom.Widget.Window.Presentation.show_child_popup
          (win, child_hold, leaf, 150, 10);
      exception
        when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
          raise;
        when others =>
          Guiyom.Widget.destroy (leaf);
          raise;
      end;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       state.is_current_owner and then
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (win) = 3 and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (win) = 3,
       "Window teardown test must begin with one live three-node popup chain.");

    release_hold (child_hold);
    release_hold (root_hold);
    cleanup (session, win, session_initialized);

    Clair.Test.Assertions.assert_true
      (reporter,
       root_finalize = 1 and then root_reclaim = 1 and then
       child_finalize = 1 and then child_reclaim = 1 and then
       leaf_finalize = 1 and then leaf_reclaim = 1,
       "Window/Session teardown must finalize and reclaim every active popup-chain node exactly once.");

    Guiyom.Widget.Button.destroy (owner);
  exception
    when others =>
      cleanup_local;
      raise;
  end test_popup_chain_window_teardown_exactly_once;

  procedure test_child_cleanup_failure_preserves_new_authority
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    win     : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    owner   : Guiyom.Widget.Button.Button_Access := null;
    root_hold : Guiyom.Widget.Widget_Access := null;
    current_child : Guiyom.Widget.Widget_Access := null;
    state : Guiyom.Widget.Window.Presentation.Popup_Publication_State;
    finalize_count : aliased Natural := 0;
    reclaim_count  : aliased Natural := 0;
    published_failure : Boolean := False;
    session_initialized : Boolean := False;

    procedure cleanup_local is
    begin
      if current_child /= null then
        Guiyom.Widget.release_live (current_child);
        current_child := null;
      end if;
      if root_hold /= null then
        Guiyom.Widget.release_live (root_hold);
        root_hold := null;
      end if;
      if owner /= null then
        Guiyom.Widget.Button.destroy (owner);
      end if;
      cleanup (session, win, session_initialized);
    exception
      when others =>
        null;
    end cleanup_local;
  begin
    Guiyom.Session.Runtime_Fixture.initialize (session);
    session_initialized := True;
    win := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 320, height => 240),
       title               => "Child Cleanup Failure");
    owner := Guiyom.Widget.Button.create ("Owner");

    declare
      root_widget : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("Root"));
    begin
      begin
        Guiyom.Widget.Window.Presentation.show_popup
          (win, root_widget, 10, 10, Guiyom.Widget.Widget_Access(owner));
      exception
        when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
          raise;
        when others =>
          Guiyom.Widget.destroy (root_widget);
          raise;
      end;
    end;
    Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
      (win, Guiyom.Widget.Widget_Access(owner), root_hold, state);

    declare
      failing_child : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Tester.create_finalize_rejecting_reclaim_probe
          (finalize_count'access, reclaim_count'access);
    begin
      begin
        Guiyom.Widget.Window.Presentation.show_child_popup
          (win, root_hold, failing_child, 100, 10);
      exception
        when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
          raise;
        when others =>
          Guiyom.Widget.destroy (failing_child);
          raise;
      end;
    end;

    declare
      replacement : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("Replacement"));
    begin
      begin
        Guiyom.Widget.Window.Presentation.show_child_popup
          (win, root_hold, replacement, 100, 60);
      exception
        when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
          published_failure := True;
        when others =>
          Guiyom.Widget.destroy (replacement);
          raise;
      end;
    end;

    Guiyom.Widget.Window.Presentation.retain_child_popup
      (win, root_hold, current_child);
    Clair.Test.Assertions.assert_true
      (reporter,
       published_failure and then current_child /= null and then
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (win) = 2 and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (win) = 2 and then
       finalize_count = 1 and then reclaim_count = 0,
       "Failed old-child cleanup must report post-publication failure while preserving the new child chain authority.");

    Guiyom.Widget.Window.Presentation.hide_popup (win);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_chain_depth_for_test (win) = 0 and then
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (win) = 0 and then
       reclaim_count = 0,
       "Later popup retirement must close the logical chain without retrying a consumed failed-reclaim authority.");

    Guiyom.Widget.release_live (current_child);
    Guiyom.Widget.release_live (root_hold);
    Guiyom.Widget.Button.destroy (owner);
    cleanup (session, win, session_initialized);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       reclaim_count,
       1,
       "Window/Session teardown must complete the deferred failed-child physical reclaim exactly once.");
  exception
    when others =>
      cleanup_local;
      raise;
  end test_child_cleanup_failure_preserves_new_authority;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Popup chain is bounded and descendant replacement preserves ancestors",
       test_bounded_popup_chain_replacement'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Active popup chain tears down exactly once with Window",
       test_popup_chain_window_teardown_exactly_once'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Child cleanup failure preserves new popup authority",
       test_child_cleanup_failure_preserves_new_authority'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Failed old popup remains owned through Window teardown",
       test_failed_old_popup_is_reclaimed_by_window_teardown'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Post-publication popup cleanup failure is not ownership-ambiguous",
       test_post_publication_cleanup_failure_is_not_ambiguous'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Overlay inside press does not request focus",
       test_overlay_inside_press_does_not_request_focus'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Overlay dismiss press does not request focus",
       test_overlay_dismiss_press_does_not_request_focus'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Plain window press requests focus",
       test_plain_window_press_requests_focus'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "No_Activate synthetic press does not request focus",
       test_no_activate_synthetic_press_does_not_request_focus'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Popup overlay removal clears popup references",
       test_popup_overlay_removal_clears_popup_references'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Failed popup staging preserves current popup",
       test_failed_popup_staging_preserves_current_popup'access);

  end run;

end Tests.Window_Overlay_Activation;

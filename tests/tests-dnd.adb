-- ============================================================================
-- tests-dnd.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with System;
with Interfaces;
with Ada.Strings.Unbounded;
with Clair.Test.Assertions;
with Guiyom.DnD;
with Guiyom.Events;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Widget;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with Guiyom.Widget.Window.Presentation;

package body Tests.DnD is

  use type Guiyom.Coord;
  use type Interfaces.Unsigned_64;
  use type Guiyom.DnD.Terminal_Result;
  use type Guiyom.Events.Event_Type;
  use type Guiyom.Widget.Window.Presentation.Overlay_Id;
  use type Guiyom.Widget.Widget_Access;
  use Ada.Strings.Unbounded;

  type Probe is new Guiyom.Widget.Object with record
    source_enabled  : Boolean := False;
    consume_press : Boolean := False;
    recapture_on_start : Boolean := False;
    nested_start_and_finish : Boolean := False;
    reenter_on_release : Boolean := False;
    reenter_on_reset : Boolean := False;
    reenter_on_leave : Boolean := False;
    release_observations : Natural := 0;
    reset_observations : Natural := 0;
    key_cancel_observations : Natural := 0;
    pointer_motions : Natural := 0;
    reenter_on_hover : Boolean := False;
    self_recapture_on_hover : Boolean := False;
    remove_on_hover : Guiyom.Widget.Window.Presentation.Overlay_Id :=
      Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
    callback_window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    target_enabled  : Boolean := False;
    drop_success      : Boolean := True;
    destroy_on_start  : Boolean := False;
    detach_on_accept  : Boolean := False;
    destroy_on_accept : Boolean := False;
    disable_on_enter : Boolean := False;
    fail_start_once   : Boolean := False;
    fail_accept_once  : Boolean := False;
    fail_enter_once   : Boolean := False;
    fail_leave_once   : Boolean := False;
    fail_drop_once    : Boolean := False;
    fail_finish_once  : Boolean := False;
    source_text     : Unbounded_String;
    accept_count    : Natural := 0;
    enter_count     : Natural := 0;
    leave_count     : Natural := 0;
    drop_count      : Natural := 0;
    finish_count    : Natural := 0;
    terminal_cancelled_count : Natural := 0;
    terminal_rejected_count  : Natural := 0;
    terminal_dropped_count   : Natural := 0;
    drag_over       : Boolean := False;
    last_result     : Guiyom.DnD.Terminal_Result := Guiyom.DnD.Cancelled;
    last_drop_text  : Unbounded_String;
  end record;

  type Probe_Access is access all Probe;

  procedure dispatch_press
    (window : Guiyom.Widget.Window.Handle; x, y : Guiyom.Coord);
  procedure dispatch_release
    (window : Guiyom.Widget.Window.Handle; x, y : Guiyom.Coord);

  overriding procedure on_button_press
    (self : in out Probe; ev : access constant Guiyom.Events.Event;
     context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_mouse_motion
    (self : in out Probe; ev : access constant Guiyom.Events.Event;
     context : Guiyom.Widget.Pointer_Context);

  overriding function on_measure
    (self        : in out Probe;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result;

  overriding function on_drag_start
    (self : in out Probe) return Guiyom.DnD.Offer;

  overriding function on_drag_accept
    (self  : in out Probe;
     offer : Guiyom.DnD.Offer) return Boolean;

  overriding procedure on_drag_enter (self : in out Probe);

  overriding procedure on_drag_leave (self : in out Probe);

  overriding function on_drag_drop
    (self  : in out Probe;
     offer : Guiyom.DnD.Offer) return Boolean;

  overriding procedure on_drag_finished
    (self   : in out Probe;
     result : Guiyom.DnD.Terminal_Result);

  overriding procedure on_button_press
    (self : in out Probe; ev : access constant Guiyom.Events.Event;
     context : Guiyom.Widget.Pointer_Context) is
  begin
    if not self.consume_press then
      Guiyom.Widget.on_button_press (Guiyom.Widget.Object(self), ev, context);
    end if;
  end on_button_press;

  overriding procedure on_mouse_motion
    (self : in out Probe; ev : access constant Guiyom.Events.Event;
     context : Guiyom.Widget.Pointer_Context)
  is
    token : Guiyom.Widget.Lock_Token;
    current : Boolean;
  begin
    Guiyom.Widget.acquire_pointer_context (self, context, token, current);
    if not current then return; end if;
    self.pointer_motions := self.pointer_motions + 1;
    Guiyom.Widget.release (token);
    Guiyom.Widget.on_mouse_motion (Guiyom.Widget.Object(self), ev, context);
  end on_mouse_motion;

  function reenter_pointer_listener
    (widget : access Guiyom.Widget.Object'class;
     ev : access constant Guiyom.Events.Event; user_data : System.Address)
    return Boolean
  is
    pragma Unreferenced (user_data);
    source : Probe renames Probe(widget.all);
  begin
    if ev.kind = Guiyom.Events.Input_Reset then
      source.reset_observations := source.reset_observations + 1;
      if source.reenter_on_reset then
        source.reenter_on_reset := False;
        dispatch_press (source.callback_window, 20, 30);
      end if;
    elsif ev.kind = Guiyom.Events.Key_Cancel then
      source.key_cancel_observations := source.key_cancel_observations + 1;
    elsif ev.kind = Guiyom.Events.Mouse_Button_Release then
      source.release_observations := source.release_observations + 1;
      if source.reenter_on_release then
        source.reenter_on_release := False;
        dispatch_press (source.callback_window, 20, 30);
      end if;
    elsif ev.kind = Guiyom.Events.Mouse_Enter and then source.self_recapture_on_hover then
      source.self_recapture_on_hover := False;
      declare
        press : aliased Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Button_Press,
           button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>), others => <>);
      begin
        source.on_button_press (press'access);
      end;
    elsif ev.kind = Guiyom.Events.Mouse_Enter and then
      source.remove_on_hover /= Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID
    then
      declare
        id : constant Guiyom.Widget.Window.Presentation.Overlay_Id := source.remove_on_hover;
      begin
        source.remove_on_hover := Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
        Guiyom.Widget.Window.Presentation.remove_overlay (source.callback_window, id);
      end;
    elsif ev.kind = Guiyom.Events.Mouse_Enter and then source.reenter_on_hover then
      source.reenter_on_hover := False;
      dispatch_press (source.callback_window, 20, 30);
    end if;
    return False;
  end reenter_pointer_listener;

  overriding function on_measure
    (self        : in out Probe;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    pragma unreferenced (self, constraints);
  begin
    return
      (minimum   => (width => 20, height => 20),
       preferred => (width => 80, height => 40));
  end on_measure;

  overriding function on_drag_start
    (self : in out Probe) return Guiyom.DnD.Offer
  is
    offer  : Guiyom.DnD.Offer;
    victim : Guiyom.Widget.Widget_Access := null;
  begin
    if not self.source_enabled then
      return Guiyom.DnD.EMPTY_OFFER;
    end if;
    if self.fail_start_once then
      self.fail_start_once := False;
      raise Program_Error with "DnD test injected drag-start failure";
    end if;

    offer := Guiyom.DnD.make_text_offer (To_String (self.source_text));
    if self.recapture_on_start then
      self.recapture_on_start := False;
      declare
        press : aliased Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Button_Press,
           button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>), others => <>);
      begin
        self.on_button_press (press'access);
      end;
    elsif self.nested_start_and_finish then
      self.nested_start_and_finish := False;
      dispatch_press (self.callback_window, 20, 30);
      dispatch_release (self.callback_window, 200, 30);
    end if;
    if self.destroy_on_start then
      victim := Guiyom.Widget.Widget_Access'(self'unchecked_access);
      Guiyom.Widget.destroy (victim);
    end if;
    return offer;
  end on_drag_start;

  overriding function on_drag_accept
    (self  : in out Probe;
     offer : Guiyom.DnD.Offer) return Boolean
  is
    parent   : Guiyom.Widget.Widget_Access := null;
    victim   : Guiyom.Widget.Widget_Access := null;
    accepted : constant Boolean :=
      self.target_enabled and then Guiyom.DnD.is_present (offer);
  begin
    self.accept_count := self.accept_count + 1;
    if self.fail_accept_once then
      self.fail_accept_once := False;
      raise Program_Error with "DnD test injected drag-accept failure";
    end if;
    if self.destroy_on_accept then
      victim := Guiyom.Widget.Widget_Access'(self'unchecked_access);
      Guiyom.Widget.destroy (victim);
      return accepted;
    elsif self.detach_on_accept then
      parent := self.get_parent_retained;
      if parent /= null then
        parent.remove_child
          (Guiyom.Widget.Widget_Access'(self'unchecked_access));
        Guiyom.Widget.release_live (parent);
        parent := null;
      end if;
    end if;

    return accepted;
  exception
    when others =>
      if parent /= null then
        Guiyom.Widget.release_live (parent);
      end if;
      raise;
  end on_drag_accept;

  overriding procedure on_drag_enter (self : in out Probe) is
  begin
    self.enter_count := self.enter_count + 1;
    self.drag_over   := True;
    if self.fail_enter_once then
      self.fail_enter_once := False;
      raise Program_Error with "DnD test injected drag-enter failure";
    end if;
    if self.disable_on_enter then
      self.set_enabled (False);
    end if;
  end on_drag_enter;

  overriding procedure on_drag_leave (self : in out Probe) is
  begin
    self.leave_count := self.leave_count + 1;
    self.drag_over   := False;
    if self.reenter_on_leave then
      self.reenter_on_leave := False;
      dispatch_press (self.callback_window, 20, 30);
    end if;
    if self.fail_leave_once then
      self.fail_leave_once := False;
      raise Program_Error with "DnD test injected drag-leave failure";
    end if;
  end on_drag_leave;

  overriding function on_drag_drop
    (self  : in out Probe;
     offer : Guiyom.DnD.Offer) return Boolean is
  begin
    if self.fail_drop_once then
      self.fail_drop_once := False;
      raise Program_Error with "DnD test injected drag-drop failure";
    end if;
    self.drop_count     := self.drop_count + 1;
    self.last_drop_text := To_Unbounded_String (Guiyom.DnD.text (offer));
    return self.drop_success;
  end on_drag_drop;

  overriding procedure on_drag_finished
    (self   : in out Probe;
     result : Guiyom.DnD.Terminal_Result) is
  begin
    if self.fail_finish_once then
      self.fail_finish_once := False;
      raise Program_Error with "DnD test injected drag-finished failure";
    end if;
    self.finish_count := self.finish_count + 1;
    self.last_result  := result;
    case result is
      when Guiyom.DnD.Cancelled =>
        self.terminal_cancelled_count := self.terminal_cancelled_count + 1;
      when Guiyom.DnD.Rejected =>
        self.terminal_rejected_count := self.terminal_rejected_count + 1;
      when Guiyom.DnD.Dropped =>
        self.terminal_dropped_count := self.terminal_dropped_count + 1;
    end case;
  end on_drag_finished;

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

  procedure dispatch_input_reset (window : Guiyom.Widget.Window.Handle)
  is
    ev : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Input_Reset,
       source => Guiyom.Events.Synthetic_Input,
       others => <>);
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Input_Reset, ev'access);
  end dispatch_input_reset;

  procedure dispatch_mouse_cancel (window : Guiyom.Widget.Window.Handle)
  is
    ev : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Cancel,
       source => Guiyom.Events.Synthetic_Input, others => <>);
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Mouse_Cancel, ev'access);
  end dispatch_mouse_cancel;

  procedure dispatch_focus_out (window : Guiyom.Widget.Window.Handle)
  is
    ev : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_Out,
       source => Guiyom.Events.Synthetic_Input, others => <>);
  begin
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Focus_Out, ev'access);
  end dispatch_focus_out;

  procedure test_offer_bounds (reporter : in out Clair.Test.Reporter.Context)
  is
    maximum : constant String (1 .. Guiyom.DnD.MAX_INLINE_UTF8_BYTES) :=
      [others => 'x'];
    too_large : constant String
      (1 .. Guiyom.DnD.MAX_INLINE_UTF8_BYTES + 1) := [others => 'x'];
    invalid_utf8 : constant String := [Character'Val (16#FF#)];
    offer    : Guiyom.DnD.Offer;
    rejected : Boolean := False;
  begin
    offer := Guiyom.DnD.make_text_offer (maximum);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.DnD.is_present (offer) and then
       Guiyom.DnD.is_valid (offer) and then
       Guiyom.DnD.text (offer) = maximum,
       "DnD must preserve the exact maximum bounded UTF-8 payload.");

    begin
      offer := Guiyom.DnD.make_text_offer (too_large);
    exception
      when Constraint_Error => rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected,
       "DnD must reject an inline payload above its explicit byte bound.");

    rejected := False;
    begin
      offer := Guiyom.DnD.make_text_offer (invalid_utf8);
    exception
      when Constraint_Error => rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected,
       "DnD must reject malformed UTF-8 before transaction publication.");
  end test_offer_bounds;

  procedure test_internal_drop_and_rejection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session     : aliased Guiyom.Session.Context;
    window      : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    source      : Probe_Access := new Probe;
    target      : Probe_Access := new Probe;
    initialized : Boolean := False;

    procedure cleanup is
    begin
      source := null;
      target := null;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;
  begin
    source.source_enabled := True;
    source.source_text := To_Unbounded_String ("internal DnD payload");
    target.target_enabled := True;

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(160)),
                 title               => "DnD internal");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 320, height => 160));
    window.set_visible (True);
    window.add_child (Guiyom.Widget.Widget_Access(source));
    window.add_child (Guiyom.Widget.Widget_Access(target));
    source.arrange ((x => 10, y => 20, width => 100, height => 80));
    target.arrange ((x => 180, y => 20, width => 100, height => 80));

    dispatch_press (window, 20, 30);
    dispatch_motion (window, 200, 30);
    dispatch_release (window, 200, 30);

    Clair.Test.Assertions.assert_true
      (reporter,
       target.enter_count = 1 and then
       target.leave_count = 1 and then
       not target.drag_over and then
       target.drop_count = 1 and then
       To_String (target.last_drop_text) = "internal DnD payload" and then
       source.finish_count = 1 and then
       source.last_result = Guiyom.DnD.Dropped,
       "same-Window DnD must deliver one bounded payload and one Dropped terminal result.");

    -- A second transaction released away from an accepting target must not
    -- replay the previous target or previous terminal result.
    dispatch_press (window, 20, 30);
    dispatch_motion (window, 140, 130);
    dispatch_release (window, 140, 130);
    Clair.Test.Assertions.assert_true
      (reporter,
       target.drop_count = 1 and then
       source.finish_count = 2 and then
       source.last_result = Guiyom.DnD.Rejected,
       "target miss must finish exactly once as Rejected without stale drop replay.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_internal_drop_and_rejection;

  procedure test_exact_pointer_dnd_authority
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    source : Probe_Access := new Probe;
    target : Probe_Access := new Probe;
    nested : Probe_Access := null;
    initialized : Boolean := False;
    release_listener, reset_listener, hover_listener, key_cancel_listener : Guiyom.Widget.Listener_Id;
    before_reset : Natural;
    before_motion : Natural;
    before_drop, before_finish : Natural;
    right_release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 200, y => 30, which => Guiyom.Events.Right, others => <>), others => <>);
    procedure cleanup is
    begin
      if source /= null then source.callback_window := Guiyom.Widget.Window.NULL_HANDLE; end if;
      if target /= null then target.callback_window := Guiyom.Widget.Window.NULL_HANDLE; end if;
      source := null;
      target := null;
      nested := null;
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    end cleanup;
  begin
    source.source_enabled := True;
    source.source_text := To_Unbounded_String ("captured source");
    target.target_enabled := True;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (context => session'unchecked_access,
       initial_client_size => (width => 320, height => 160),
       title => "Exact DnD pointer authority");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (0, 0, 320, 160));
    window.set_visible (True);
    window.add_child (Guiyom.Widget.Widget_Access(source));
    window.add_child (Guiyom.Widget.Widget_Access(target));
    source.arrange ((10, 20, 100, 80));
    target.arrange ((180, 20, 100, 80));
    source.callback_window := window;
    target.callback_window := window;
    release_listener := source.add_listener
      (Guiyom.Events.Mouse_Button_Release, reenter_pointer_listener'access);
    reset_listener := source.add_listener
      (Guiyom.Events.Input_Reset, reenter_pointer_listener'access);
    key_cancel_listener := source.add_listener
      (Guiyom.Events.Key_Cancel, reenter_pointer_listener'access);
    hover_listener := target.add_listener
      (Guiyom.Events.Mouse_Enter, reenter_pointer_listener'access);

    dispatch_press (window, 20, 30);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Mouse_Button_Release, right_release'access);
    Clair.Test.Assertions.assert_true (reporter,
      source.release_observations = 1 and then source.finish_count = 0,
      "Unmatched native release must remain observable without terminating Left-button DnD.");
    dispatch_release (window, 200, 30);
    Clair.Test.Assertions.assert_true (reporter,
      target.drop_count = 1 and then source.finish_count = 1,
      "The matching release must still complete the original exact DnD transaction; drop=" &
      Natural'Image(target.drop_count) & " finish=" & Natural'Image(source.finish_count) &
      " result=" & Guiyom.DnD.Terminal_Result'Image(source.last_result));

    before_motion := source.pointer_motions;
    target.reenter_on_hover := True;
    dispatch_press (window, 20, 30);
    dispatch_motion (window, 200, 30);
    Clair.Test.Assertions.assert_equal_natural (reporter,
      source.pointer_motions, before_motion,
      "Old native motion must not acquire a new capture after a hover listener recaptures.");
    dispatch_motion (window, 21, 30);
    Clair.Test.Assertions.assert_equal_natural (reporter,
      source.pointer_motions, before_motion + 1,
      "A fresh native motion must retain the new gesture's own authority.");
    dispatch_release (window, 140, 130);

    before_drop := target.drop_count;
    source.reenter_on_release := True;
    dispatch_press (window, 20, 30);
    dispatch_release (window, 200, 30);
    Clair.Test.Assertions.assert_equal_natural (reporter, target.drop_count, before_drop,
      "An old release must not drop a replacement drag created by its source listener.");
    dispatch_release (window, 200, 30);
    Clair.Test.Assertions.assert_equal_natural (reporter, target.drop_count, before_drop + 1,
      "The replacement drag must retain its own matching release authority.");

    before_drop := target.drop_count;
    source.set_focusable (True);
    window.request_widget_focus (Guiyom.Widget.Widget_Access(source));
    source.reenter_on_reset := True;
    before_reset := source.reset_observations;
    dispatch_press (window, 20, 30);
    dispatch_input_reset (window);
    Clair.Test.Assertions.assert_true (reporter,
      source.reset_observations = before_reset + 1 and then source.key_cancel_observations = 0,
      "Focused captured input reset must deliver its original fact once without inventing Key_Cancel.");
    dispatch_release (window, 200, 30);
    Clair.Test.Assertions.assert_equal_natural (reporter, target.drop_count, before_drop + 1,
      "Focused-first reset and exact root retirement must preserve callback-created pointer capture.");

    before_drop := target.drop_count;
    before_finish := source.finish_count;
    dispatch_press (window, 20, 30);
    dispatch_motion (window, 200, 30);
    target.reenter_on_leave := True;
    dispatch_release (window, 200, 30);
    Clair.Test.Assertions.assert_true (reporter,
      target.drop_count = before_drop and then source.finish_count = before_finish + 1,
      "A target-leave callback recapture must revoke the old terminal drop while preserving its exact cleanup.");
    dispatch_release (window, 200, 30);
    Clair.Test.Assertions.assert_equal_natural (reporter, target.drop_count, before_drop + 1,
      "A drag created during old target-leave cleanup must retain its own drop authority.");

    before_drop := target.drop_count;
    before_finish := source.finish_count;
    source.recapture_on_start := True;
    dispatch_press (window, 20, 30);
    dispatch_release (window, 200, 30);
    Clair.Test.Assertions.assert_true (reporter,
      target.drop_count = before_drop and then source.finish_count = before_finish,
      "Direct source recapture during on_drag_start must reject the obsolete offer before publication.");

    before_drop := target.drop_count;
    before_finish := source.finish_count;
    source.nested_start_and_finish := True;
    dispatch_press (window, 20, 30);
    dispatch_release (window, 200, 30);
    Clair.Test.Assertions.assert_true (reporter,
      target.drop_count = before_drop + 1 and then source.finish_count = before_finish + 1,
      "A nested start-and-finish must not let the outer on_drag_start resurrect an old offer.");

    nested := new Probe;
    nested.source_enabled := True;
    nested.source_text := To_Unbounded_String ("geometric descendant");
    source.add_child (Guiyom.Widget.Widget_Access(nested));
    nested.arrange ((0, 0, 100, 80));
    source.consume_press := True;
    dispatch_press (window, 20, 30);
    dispatch_release (window, 200, 30);
    Clair.Test.Assertions.assert_true (reporter,
      To_String (target.last_drop_text) = "captured source" and then nested.finish_count = 0,
      "A local-consuming container, not a geometric descendant, owns the actual DnD source claim.");
    declare
      root : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Window.Tester.retain_widget_for_test (window);
    begin
      Guiyom.Widget.Tester.set_pointer_epoch_while_idle_for_test
        (root.all, Interfaces.Unsigned_64'Last - 1);
      Guiyom.Widget.Tester.set_pointer_epoch_while_idle_for_test
        (source.all, Interfaces.Unsigned_64'Last - 1);
      declare
        owned : constant Guiyom.Widget.Widget_Access := root;
      begin
        root := null;
        Guiyom.Widget.release_live (owned);
      end;
    exception
      when others =>
        if root /= null then Guiyom.Widget.release_live (root); end if;
        raise;
    end;
    before_drop := target.drop_count;
    dispatch_press (window, 20, 30);
    dispatch_release (window, 200, 30);
    Clair.Test.Assertions.assert_equal_natural (reporter,
      target.drop_count, before_drop + 1,
      "The final representable root/source claims must preserve exact normal DnD completion.");
    source.remove_listener (Guiyom.Events.Mouse_Button_Release, release_listener);
    source.remove_listener (Guiyom.Events.Input_Reset, reset_listener);
    target.remove_listener (Guiyom.Events.Mouse_Enter, hover_listener);
    source.remove_listener (Guiyom.Events.Key_Cancel, key_cancel_listener);
    cleanup;
  exception
    when others => cleanup; raise;
  end test_exact_pointer_dnd_authority;

  procedure test_overlay_pointer_observation_reentry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check (independent_boundary : Boolean) is
      session : aliased Guiyom.Session.Context;
      window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
      source : Probe_Access := null;
      overlay : Probe_Access := null;
      overlay_hold : Guiyom.Widget.Widget_Access := null;
      adopted : Boolean := False;
      initialized : Boolean := False;
      id : Guiyom.Widget.Window.Presentation.Overlay_Id;
      procedure release_hold is
        owned : constant Guiyom.Widget.Widget_Access := overlay_hold;
      begin
        overlay_hold := null;
        if owned /= null then Guiyom.Widget.release_live (owned); end if;
      end release_hold;
      procedure cleanup is
        orphan : Guiyom.Widget.Widget_Access;
      begin
        if overlay /= null then
          overlay.callback_window := Guiyom.Widget.Window.NULL_HANDLE;
          if not adopted then
            orphan := Guiyom.Widget.Widget_Access(overlay);
            Guiyom.Widget.destroy (orphan);
          end if;
          overlay := null;
        end if;
        source := null;
        if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
        release_hold;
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
         initial_client_size => (width => 320, height => 160),
         title => "Overlay pointer observation");
      Guiyom.Widget.Window.Tester.arrange_for_test (window, (0, 0, 320, 160));
      window.set_visible (True);
      source := new Probe;
      window.add_child (Guiyom.Widget.Widget_Access(source));
      source.arrange ((10, 20, 100, 80));
      overlay := new Probe;
      if independent_boundary then
        Guiyom.Widget.Tester.initialize_lock_boundary_for_test (overlay.all);
      end if;
      overlay.callback_window := window;
      overlay.add_listener (Guiyom.Events.Mouse_Enter, reenter_pointer_listener'access);
      if not Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(overlay)) then
        raise Program_Error with "Overlay observation fixture retain failed";
      end if;
      overlay_hold := Guiyom.Widget.Widget_Access(overlay);
      id := Guiyom.Widget.Window.Presentation.add_overlay
        (window, Guiyom.Widget.Widget_Access(overlay), 180, 20);
      adopted := True;
      overlay.arrange ((0, 0, 100, 80));

      overlay.self_recapture_on_hover := True;
      dispatch_motion (window, 200, 30);
      Clair.Test.Assertions.assert_equal_natural (reporter, overlay.pointer_motions, 0,
        "Old overlay motion must not obtain fresh target authority after hover callback recapture.");
      dispatch_motion (window, 201, 30);
      Clair.Test.Assertions.assert_equal_natural (reporter, overlay.pointer_motions, 1,
        "Fresh overlay motion must use the target's new exact capture.");

      dispatch_motion (window, 140, 130);
      overlay.reenter_on_hover := True;
      dispatch_motion (window, 200, 30);
      Clair.Test.Assertions.assert_equal_natural (reporter, overlay.pointer_motions, 1,
        "A hover callback's new base Window press must supersede the old overlay route.");
      dispatch_motion (window, 201, 30);
      Clair.Test.Assertions.assert_equal_natural (reporter, overlay.pointer_motions, 2,
        "The next native overlay motion remains independently admissible.");

      dispatch_motion (window, 140, 130);
      overlay.remove_on_hover := id;
      dispatch_motion (window, 200, 30);
      Clair.Test.Assertions.assert_true (reporter,
        overlay.pointer_motions = 2 and then
        Guiyom.Widget.Window.Tester.active_overlay_count_for_test (window) = 0,
        "Logical overlay removal must revoke the saved target observation before deferred cleanup.");
      overlay := null;
      release_hold;
      cleanup;
    exception
      when others => cleanup; raise;
    end check;
  begin
    check (False);
    check (True);
  end test_overlay_pointer_observation_reentry;

  procedure test_reset_and_reentrant_target_detach
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session     : aliased Guiyom.Session.Context;
    window      : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    source      : Probe_Access := new Probe;
    target      : Probe_Access := new Probe;
    initialized : Boolean := False;
    target_detached : Boolean := False;

    procedure cleanup is
      detached_widget : Guiyom.Widget.Widget_Access := null;
    begin
      source := null;
      if target_detached and then target /= null then
        detached_widget := Guiyom.Widget.Widget_Access(target);
      end if;
      target := null;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if detached_widget /= null then
        Guiyom.Widget.destroy (detached_widget);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;
  begin
    source.source_enabled := True;
    source.source_text := To_Unbounded_String ("cancel me");
    target.target_enabled := True;

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(160)),
                 title               => "DnD cancel");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 320, height => 160));
    window.set_visible (True);
    window.add_child (Guiyom.Widget.Widget_Access(source));
    window.add_child (Guiyom.Widget.Widget_Access(target));
    source.arrange ((x => 10, y => 20, width => 100, height => 80));
    target.arrange ((x => 180, y => 20, width => 100, height => 80));

    dispatch_press (window, 20, 30);
    dispatch_motion (window, 200, 30);
    dispatch_input_reset (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       target.enter_count = 1 and then
       target.leave_count = 1 and then
       not target.drag_over and then
       target.drop_count = 0 and then
       source.finish_count = 1 and then
       source.last_result = Guiyom.DnD.Cancelled,
       "Input_Reset must retire active DnD presentation and transaction exactly once without publishing a drop.");

    target.detach_on_accept := True;
    dispatch_press (window, 20, 30);
    dispatch_motion (window, 200, 30);
    target_detached := True;
    dispatch_release (window, 200, 30);

    Clair.Test.Assertions.assert_true
      (reporter,
       target.drop_count = 0 and then
       source.finish_count = 2 and then
       source.last_result = Guiyom.DnD.Rejected and then
       target.get_parent = null,
       "target detach during acceptance must invalidate the stale hit and reject the drop.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_reset_and_reentrant_target_detach;

  procedure test_reentrant_participant_destruction
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session      : aliased Guiyom.Session.Context;
    window       : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    first_source : Probe_Access := new Probe;
    first_target : Probe_Access := new Probe;
    second_source : Probe_Access := null;
    second_target : Probe_Access := null;
    initialized  : Boolean := False;

    procedure cleanup is
    begin
      first_source  := null;
      first_target  := null;
      second_source := null;
      second_target := null;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;
  begin
    first_source.source_enabled   := True;
    first_source.destroy_on_start := True;
    first_source.source_text      := To_Unbounded_String ("self destroy");
    first_target.target_enabled   := True;

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(160)),
                 title               => "DnD destroy");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 320, height => 160));
    window.set_visible (True);
    window.add_child (Guiyom.Widget.Widget_Access(first_source));
    window.add_child (Guiyom.Widget.Widget_Access(first_target));
    first_source.arrange ((x => 10, y => 20, width => 100, height => 80));
    first_target.arrange ((x => 180, y => 20, width => 100, height => 80));

    dispatch_press (window, 20, 30);
    first_source := null;
    dispatch_motion (window, 200, 30);
    dispatch_release (window, 200, 30);
    Clair.Test.Assertions.assert_true
      (reporter,
       first_target.drop_count = 0,
       "source self-destruction during drag start must prevent transaction publication.");

    -- Keep the first target present as an underlying hit-test participant, but
    -- disable its DnD admission so the second phase proves stale-target rejection
    -- rather than intentionally falling through to another valid target.
    first_target.target_enabled := False;

    second_source := new Probe;
    second_target := new Probe;
    second_source.source_enabled := True;
    second_source.source_text := To_Unbounded_String ("target destroy");
    second_target.target_enabled := True;
    second_target.destroy_on_accept := True;
    window.add_child (Guiyom.Widget.Widget_Access(second_source));
    window.add_child (Guiyom.Widget.Widget_Access(second_target));
    second_source.arrange ((x => 10, y => 20, width => 100, height => 80));
    second_target.arrange ((x => 180, y => 20, width => 100, height => 80));

    dispatch_press (window, 20, 30);
    dispatch_motion (window, 200, 30);
    second_target := null;
    dispatch_release (window, 200, 30);
    Clair.Test.Assertions.assert_true
      (reporter,
       second_source.finish_count = 1 and then
       second_source.last_result = Guiyom.DnD.Rejected,
       "target self-destruction during acceptance must reject without stale callback use.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_reentrant_participant_destruction;

  procedure test_terminal_participant_revalidation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window  : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;

    source_destroy : Probe_Access := new Probe;
    target_destroy : Probe_Access := new Probe;
    source_disable : Probe_Access := new Probe;
    target_for_disabled_source : Probe_Access := new Probe;
    source_for_disabled_target : Probe_Access := new Probe;
    target_disable : Probe_Access := new Probe;

    initialized : Boolean := False;

    procedure cleanup is
    begin
      source_destroy := null;
      target_destroy := null;
      source_disable := null;
      target_for_disabled_source := null;
      source_for_disabled_target := null;
      target_disable := null;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;
  begin
    source_destroy.source_enabled := True;
    source_destroy.source_text := To_Unbounded_String ("destroyed source");
    target_destroy.target_enabled := True;

    source_disable.source_enabled := True;
    source_disable.source_text := To_Unbounded_String ("disabled source");
    target_for_disabled_source.target_enabled := True;

    source_for_disabled_target.source_enabled := True;
    source_for_disabled_target.source_text := To_Unbounded_String ("disabled target");
    target_disable.target_enabled := True;

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(360),
                    height => Guiyom.Extent(380)),
                 title               => "DnD terminal revalidation");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 360, height => 380));
    window.set_visible (True);

    window.add_child (Guiyom.Widget.Widget_Access(source_destroy));
    window.add_child (Guiyom.Widget.Widget_Access(target_destroy));
    source_destroy.arrange ((x => 10, y => 20, width => 100, height => 80));
    target_destroy.arrange ((x => 200, y => 20, width => 100, height => 80));

    window.add_child (Guiyom.Widget.Widget_Access(source_disable));
    window.add_child (Guiyom.Widget.Widget_Access(target_for_disabled_source));
    source_disable.arrange ((x => 10, y => 140, width => 100, height => 80));
    target_for_disabled_source.arrange
      ((x => 200, y => 140, width => 100, height => 80));

    window.add_child (Guiyom.Widget.Widget_Access(source_for_disabled_target));
    window.add_child (Guiyom.Widget.Widget_Access(target_disable));
    source_for_disabled_target.arrange
      ((x => 10, y => 260, width => 100, height => 80));
    target_disable.arrange ((x => 200, y => 260, width => 100, height => 80));

    -- Source destruction after target admission invalidates the terminal drop.
    dispatch_press (window, 20, 30);
    dispatch_motion (window, 220, 30);
    declare
      victim : Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access(source_destroy);
    begin
      Guiyom.Widget.destroy (victim);
    end;
    source_destroy := null;
    dispatch_release (window, 220, 30);
    Clair.Test.Assertions.assert_true
      (reporter,
       target_destroy.drop_count = 0,
       "destroyed source must invalidate a previously accepted target before drop.");

    -- Disabling the source cancels rather than publishing a drop, while the
    -- still-live source receives one terminal cleanup notification.
    dispatch_press (window, 20, 150);
    dispatch_motion (window, 220, 150);
    source_disable.set_enabled (False);
    dispatch_release (window, 220, 150);
    Clair.Test.Assertions.assert_true
      (reporter,
       target_for_disabled_source.drop_count = 0 and then
       source_disable.finish_count = 1 and then
       source_disable.last_result = Guiyom.DnD.Cancelled,
       "disabled source must cancel active DnD before terminal drop publication.");

    -- A target disabled after admission is removed from the current target on
    -- release-coordinate revalidation and cannot receive a stale drop callback.
    dispatch_press (window, 20, 270);
    dispatch_motion (window, 220, 270);
    target_disable.set_enabled (False);
    dispatch_release (window, 220, 270);
    Clair.Test.Assertions.assert_true
      (reporter,
       target_disable.enter_count = 1 and then
       target_disable.leave_count = 1 and then
       not target_disable.drag_over and then
       target_disable.drop_count = 0 and then
       source_for_disabled_target.finish_count = 1 and then
       source_for_disabled_target.last_result = Guiyom.DnD.Rejected,
       "disabled target must be rejected by terminal release-coordinate revalidation.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_terminal_participant_revalidation;

  procedure test_terminal_cancellation_and_window_teardown
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session     : aliased Guiyom.Session.Context;
    window      : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    source      : Probe_Access := new Probe;
    target      : Probe_Access := new Probe;
    initialized : Boolean := False;
    source_hold : Boolean := False;
    target_hold : Boolean := False;

    procedure cleanup is
    begin
      if source_hold and then source /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(source));
        source_hold := False;
      end if;
      if target_hold and then target /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(target));
        target_hold := False;
      end if;
      source := null;
      target := null;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;
  begin
    source.source_enabled := True;
    source.source_text := To_Unbounded_String ("terminal cancellation");
    target.target_enabled := True;

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(160)),
                 title               => "DnD cancellation");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 320, height => 160));
    window.set_visible (True);
    window.add_child (Guiyom.Widget.Widget_Access(source));
    window.add_child (Guiyom.Widget.Widget_Access(target));
    source.arrange ((x => 10, y => 20, width => 100, height => 80));
    target.arrange ((x => 180, y => 20, width => 100, height => 80));

    dispatch_press (window, 20, 30);
    dispatch_motion (window, 200, 30);
    dispatch_mouse_cancel (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       source.finish_count = 1 and then
       source.last_result = Guiyom.DnD.Cancelled and then
       target.enter_count = 1 and then target.leave_count = 1 and then
       not target.drag_over and then target.drop_count = 0,
       "Mouse_Cancel must retire accepted-target presentation and finish once as Cancelled.");

    dispatch_press (window, 20, 30);
    dispatch_motion (window, 200, 30);
    dispatch_focus_out (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       source.finish_count = 2 and then
       source.last_result = Guiyom.DnD.Cancelled and then
       target.enter_count = 2 and then target.leave_count = 2 and then
       not target.drag_over and then target.drop_count = 0,
       "Focus_Out must retire accepted-target presentation and finish once as Cancelled.");

    source_hold := Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(source));
    target_hold := Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(target));
    if not source_hold or else not target_hold then
      raise Program_Error with "DnD teardown fixture could not retain participants";
    end if;

    dispatch_press (window, 20, 30);
    dispatch_motion (window, 200, 30);
    Guiyom.Widget.Window.destroy (window);

    Clair.Test.Assertions.assert_true
      (reporter,
       source.finish_count = 2 and then
       target.leave_count = 2 and then
       target.drop_count = 0,
       "Window retirement must clear DnD ownership without reentering application callbacks.");

    declare
      source_widget : constant Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(source);
      target_widget : constant Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(target);
    begin
      source := null;
      target := null;
      Guiyom.Widget.release_live (source_widget);
      source_hold := False;
      Guiyom.Widget.release_live (target_widget);
      target_hold := False;
    end;

    cleanup;
  exception
    when others => cleanup; raise;
  end test_terminal_cancellation_and_window_teardown;

  procedure test_window_transaction_isolation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session     : aliased Guiyom.Session.Context;
    first_window  : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    second_window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    first_source  : Probe_Access := new Probe;
    first_target  : Probe_Access := new Probe;
    second_source : Probe_Access := new Probe;
    second_target : Probe_Access := new Probe;
    initialized : Boolean := False;

    procedure cleanup is
    begin
      first_source := null; first_target := null;
      second_source := null; second_target := null;
      if not first_window.is_null then Guiyom.Widget.Window.destroy (first_window); end if;
      if not second_window.is_null then Guiyom.Widget.Window.destroy (second_window); end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;
  begin
    first_source.source_enabled := True;
    first_source.source_text := To_Unbounded_String ("first window");
    first_target.target_enabled := True;
    second_source.source_enabled := True;
    second_source.source_text := To_Unbounded_String ("second window");
    second_target.target_enabled := True;

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    first_window := Guiyom.Widget.Window.create
                      (context             => session'unchecked_access,
                       initial_client_size =>
                         (width  => Guiyom.Extent(320),
                          height => Guiyom.Extent(160)),
                       title               => "DnD first");
    second_window := Guiyom.Widget.Window.create
                       (context             => session'unchecked_access,
                        initial_client_size =>
                          (width  => Guiyom.Extent(320),
                           height => Guiyom.Extent(160)),
                        title               => "DnD second");
    Guiyom.Widget.Window.Tester.arrange_for_test
      (first_window, (x => 0, y => 0, width => 320, height => 160));
    Guiyom.Widget.Window.Tester.arrange_for_test
      (second_window, (x => 0, y => 0, width => 320, height => 160));
    first_window.set_visible (True);
    second_window.set_visible (True);

    first_window.add_child (Guiyom.Widget.Widget_Access(first_source));
    first_window.add_child (Guiyom.Widget.Widget_Access(first_target));
    second_window.add_child (Guiyom.Widget.Widget_Access(second_source));
    second_window.add_child (Guiyom.Widget.Widget_Access(second_target));
    first_source.arrange ((x => 10, y => 20, width => 100, height => 80));
    first_target.arrange ((x => 180, y => 20, width => 100, height => 80));
    second_source.arrange ((x => 10, y => 20, width => 100, height => 80));
    second_target.arrange ((x => 180, y => 20, width => 100, height => 80));

    dispatch_press (first_window, 20, 30);
    dispatch_motion (first_window, 200, 30);
    dispatch_press (second_window, 20, 30);
    dispatch_motion (second_window, 200, 30);
    dispatch_release (second_window, 200, 30);

    Clair.Test.Assertions.assert_true
      (reporter,
       second_target.drop_count = 1 and then
       second_source.finish_count = 1 and then
       second_source.last_result = Guiyom.DnD.Dropped and then
       first_target.drag_over and then first_target.drop_count = 0 and then
       first_source.finish_count = 0,
       "two Windows in one Session must own independent active DnD transactions.");

    dispatch_mouse_cancel (first_window);
    Clair.Test.Assertions.assert_true
      (reporter,
       first_target.leave_count = 1 and then not first_target.drag_over and then
       first_source.finish_count = 1 and then
       first_source.last_result = Guiyom.DnD.Cancelled and then
       second_target.drop_count = 1 and then second_source.finish_count = 1,
       "retiring one Window transaction must not replay or mutate the other Window transaction.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_window_transaction_isolation;

  procedure test_target_presentation_transitions
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session     : aliased Guiyom.Session.Context;
    window      : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    source      : Probe_Access := new Probe;
    first       : Probe_Access := new Probe;
    second      : Probe_Access := new Probe;
    rejecting   : Probe_Access := new Probe;
    initialized : Boolean := False;

    procedure cleanup is
    begin
      source    := null;
      first     := null;
      second    := null;
      rejecting := null;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;
  begin
    source.source_enabled := True;
    source.source_text := To_Unbounded_String ("presentation payload");
    first.target_enabled := True;
    second.target_enabled := True;
    rejecting.target_enabled := False;

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(440),
                    height => Guiyom.Extent(160)),
                 title               => "DnD presentation");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 440, height => 160));
    window.set_visible (True);
    window.add_child (Guiyom.Widget.Widget_Access(source));
    window.add_child (Guiyom.Widget.Widget_Access(first));
    window.add_child (Guiyom.Widget.Widget_Access(second));
    window.add_child (Guiyom.Widget.Widget_Access(rejecting));
    source.arrange ((x => 10, y => 20, width => 80, height => 80));
    first.arrange ((x => 110, y => 20, width => 80, height => 80));
    second.arrange ((x => 210, y => 20, width => 80, height => 80));
    rejecting.arrange ((x => 310, y => 20, width => 80, height => 80));

    dispatch_press (window, 20, 30);
    dispatch_motion (window, 120, 30);
    Clair.Test.Assertions.assert_true
      (reporter,
       first.accept_count = 1 and then first.enter_count = 1 and then
       first.leave_count = 0 and then first.drag_over,
       "first accepted target must receive one enter and remain presented.");

    dispatch_motion (window, 220, 30);
    Clair.Test.Assertions.assert_true
      (reporter,
       first.leave_count = 1 and then not first.drag_over and then
       second.accept_count = 1 and then second.enter_count = 1 and then
       second.leave_count = 0 and then second.drag_over,
       "target replacement must leave the old target once and enter the new target once.");

    dispatch_motion (window, 320, 30);
    Clair.Test.Assertions.assert_true
      (reporter,
       second.leave_count = 1 and then not second.drag_over and then
       rejecting.accept_count = 1 and then rejecting.enter_count = 0 and then
       rejecting.leave_count = 0 and then not rejecting.drag_over,
       "rejected target must clear prior presentation without receiving enter or leave presentation callbacks.");

    dispatch_motion (window, 120, 30);
    dispatch_input_reset (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       first.accept_count = 2 and then first.enter_count = 2 and then
       first.leave_count = 2 and then not first.drag_over and then
       source.finish_count = 1 and then
       source.last_result = Guiyom.DnD.Cancelled,
       "re-entered target must receive one fresh enter and reset must retire it with one matching leave.");

    -- Presentation callbacks may reenter Guiyom. If the target disables itself
    -- during enter, the same dispatch must retire presentation immediately.
    first.disable_on_enter := True;
    first.set_enabled (True);
    dispatch_press (window, 20, 30);
    dispatch_motion (window, 120, 30);
    dispatch_release (window, 120, 30);
    Clair.Test.Assertions.assert_true
      (reporter,
       first.accept_count = 3 and then first.enter_count = 3 and then
       first.leave_count = 3 and then not first.drag_over and then
       not first.is_enabled and then
       source.finish_count = 2 and then
       source.last_result = Guiyom.DnD.Rejected,
       "target disablement from on_drag_enter must retire presentation in the same dispatch and reject terminal drop.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_target_presentation_transitions;

  procedure test_callback_failure_cleanup
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session     : aliased Guiyom.Session.Context;
    window      : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    source      : Probe_Access := new Probe;
    target      : Probe_Access := new Probe;
    initialized : Boolean := False;
    preserved_failures : Natural := 0;

    procedure cleanup is
    begin
      source := null;
      target := null;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;

    procedure expect_message
      (expected : String;
       action   : not null access procedure)
    is
      matched : Boolean := False;
    begin
      begin
        action.all;
      exception
        when error : Program_Error =>
          matched := Ada.Exceptions.Exception_Message (error) = expected;
      end;
      if not matched then
        raise Program_Error with
          "DnD callback failure did not preserve the first causative exception: " &
          expected;
      end if;
      preserved_failures := preserved_failures + 1;
    end expect_message;

    procedure successful_drop is
    begin
      dispatch_press (window, 20, 30);
      dispatch_motion (window, 200, 30);
      dispatch_release (window, 200, 30);
    end successful_drop;

    procedure fail_start is
    begin
      dispatch_press (window, 20, 30);
    end fail_start;

    procedure fail_accept is
    begin
      dispatch_press (window, 20, 30);
      dispatch_motion (window, 200, 30);
    end fail_accept;

    procedure fail_enter is
    begin
      dispatch_press (window, 20, 30);
      dispatch_motion (window, 200, 30);
    end fail_enter;

    procedure fail_leave is
    begin
      dispatch_press (window, 20, 30);
      dispatch_motion (window, 200, 30);
      dispatch_motion (window, 140, 130);
    end fail_leave;

    procedure fail_drop is
    begin
      dispatch_press (window, 20, 30);
      dispatch_motion (window, 200, 30);
      dispatch_release (window, 200, 30);
    end fail_drop;

    procedure fail_finish is
    begin
      dispatch_press (window, 20, 30);
      dispatch_motion (window, 200, 30);
      dispatch_release (window, 200, 30);
    end fail_finish;
  begin
    source.source_enabled := True;
    source.source_text := To_Unbounded_String ("callback failure payload");
    target.target_enabled := True;

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(160)),
                 title               => "DnD callback failure");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 320, height => 160));
    window.set_visible (True);
    window.add_child (Guiyom.Widget.Widget_Access(source));
    window.add_child (Guiyom.Widget.Widget_Access(target));
    source.arrange ((x => 10, y => 20, width => 100, height => 80));
    target.arrange ((x => 180, y => 20, width => 100, height => 80));

    source.fail_start_once := True;
    expect_message ("DnD test injected drag-start failure", fail_start'access);
    successful_drop;

    target.fail_accept_once := True;
    expect_message ("DnD test injected drag-accept failure", fail_accept'access);
    successful_drop;

    target.fail_enter_once := True;
    expect_message ("DnD test injected drag-enter failure", fail_enter'access);
    successful_drop;

    target.fail_leave_once := True;
    expect_message ("DnD test injected drag-leave failure", fail_leave'access);
    successful_drop;

    target.fail_drop_once := True;
    expect_message ("DnD test injected drag-drop failure", fail_drop'access);
    successful_drop;

    source.fail_finish_once := True;
    expect_message ("DnD test injected drag-finished failure", fail_finish'access);
    successful_drop;

    dispatch_motion (window, 320, 140);
    Clair.Test.Assertions.assert_true
      (reporter,
       preserved_failures = 6 and then
       source.finish_count = 6 and then
       source.terminal_dropped_count = 6 and then
       target.drop_count = 7 and then
       not target.drag_over,
       "callback failures must preserve their primary exception and leave the next transaction usable.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test (source.all) = 0 and then
       Guiyom.Widget.Tester.active_reference_count_for_test (target.all) = 0,
       "callback-failure cleanup must return participant retains to baseline.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_callback_failure_cleanup;

  procedure test_full_transaction_stress
    (reporter : in out Clair.Test.Reporter.Context)
  is
    TOTAL_CYCLES : constant Positive := 100_000;
    DROP_CYCLES : constant Natural := TOTAL_CYCLES / 3;
    CANCEL_CYCLES : constant Natural := TOTAL_CYCLES / 3;
    REJECT_CYCLES : constant Natural :=
      TOTAL_CYCLES - DROP_CYCLES - CANCEL_CYCLES;
    ACCEPTED_CYCLES : constant Natural := DROP_CYCLES + CANCEL_CYCLES;

    session     : aliased Guiyom.Session.Context;
    window      : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    source      : Probe_Access := new Probe;
    target      : Probe_Access := new Probe;
    initialized : Boolean := False;

    procedure cleanup is
    begin
      source := null;
      target := null;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;
  begin
    source.source_enabled := True;
    source.source_text := To_Unbounded_String ("long-run transaction payload");
    target.target_enabled := True;

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(160)),
                 title               => "DnD transaction stress");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 320, height => 160));
    window.set_visible (True);
    window.add_child (Guiyom.Widget.Widget_Access(source));
    window.add_child (Guiyom.Widget.Widget_Access(target));
    source.arrange ((x => 10, y => 20, width => 100, height => 80));
    target.arrange ((x => 180, y => 20, width => 100, height => 80));

    for index in 1 .. TOTAL_CYCLES loop
      dispatch_press (window, 20, 30);
      case index mod 3 is
        when 0 =>
          dispatch_motion (window, 200, 30);
          dispatch_release (window, 200, 30);
        when 1 =>
          dispatch_release (window, 140, 130);
        when 2 =>
          dispatch_motion (window, 200, 30);
          dispatch_mouse_cancel (window);
        when others =>
          raise Program_Error with "unreachable DnD stress partition";
      end case;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       source.finish_count = TOTAL_CYCLES and then
       source.terminal_dropped_count = DROP_CYCLES and then
       source.terminal_cancelled_count = CANCEL_CYCLES and then
       source.terminal_rejected_count = REJECT_CYCLES and then
       target.accept_count = ACCEPTED_CYCLES and then
       target.enter_count = ACCEPTED_CYCLES and then
       target.leave_count = ACCEPTED_CYCLES and then
       not target.drag_over and then
       target.drop_count = DROP_CYCLES and then
       source.last_result = Guiyom.DnD.Rejected,
       "100,000 mixed full transactions must preserve exact terminal and presentation counts.");

    -- The rejected path never admits a target; accepted drop/cancel paths must
    -- leave no transaction retain behind. Move ordinary hover to root-only space
    -- before checking lifetime accounting.
    dispatch_motion (window, 320, 140);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test (source.all) = 0 and then
       Guiyom.Widget.Tester.active_reference_count_for_test (target.all) = 0,
       "100,000 mixed full transactions must return participant retains to baseline.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_full_transaction_stress;

  procedure test_same_target_motion_stress
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session     : aliased Guiyom.Session.Context;
    window      : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    source      : Probe_Access := new Probe;
    target      : Probe_Access := new Probe;
    initialized : Boolean := False;

    procedure cleanup is
    begin
      source := null;
      target := null;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    exception
      when others => null;
    end cleanup;
  begin
    source.source_enabled := True;
    source.source_text := To_Unbounded_String ("stress payload");
    target.target_enabled := True;

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(160)),
                 title               => "DnD stress");
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (x => 0, y => 0, width => 320, height => 160));
    window.set_visible (True);
    window.add_child (Guiyom.Widget.Widget_Access(source));
    window.add_child (Guiyom.Widget.Widget_Access(target));
    source.arrange ((x => 10, y => 20, width => 100, height => 80));
    target.arrange ((x => 180, y => 20, width => 100, height => 80));

    dispatch_press (window, 20, 30);
    dispatch_motion (window, 200, 30);
    for index in 1 .. 100_000 loop
      dispatch_motion (window, 200 + Guiyom.Coord(index mod 2), 30);
    end loop;
    dispatch_release (window, 200, 30);

    Clair.Test.Assertions.assert_true
      (reporter,
       target.accept_count = 1 and then
       target.enter_count = 1 and then
       target.leave_count = 1 and then
       not target.drag_over and then
       target.drop_count = 1 and then
       source.finish_count = 1 and then
       source.last_result = Guiyom.DnD.Dropped,
       "100,000 unchanged same-target motions must not repeat target negotiation or terminal delivery.");

    -- Move ordinary hover away after release so only persistent ownership would
    -- remain.  The DnD transaction must have returned every source/target retain.
    dispatch_motion (window, 320, 140);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test (source.all) = 0 and then
       Guiyom.Widget.Tester.active_reference_count_for_test (target.all) = 0,
       "DnD stress must return source/target lifetime retains to baseline.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_same_target_motion_stress;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Overlay pointer observations fence callback reentry",
       test_overlay_pointer_observation_reentry'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "DnD exact pointer authority and callback recapture",
       test_exact_pointer_dnd_authority'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "DnD bounded offer contract", test_offer_bounds'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "DnD internal drop and rejection", test_internal_drop_and_rejection'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "DnD reset and reentrant target detach", test_reset_and_reentrant_target_detach'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "DnD reentrant participant destruction", test_reentrant_participant_destruction'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "DnD terminal participant revalidation", test_terminal_participant_revalidation'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "DnD cancellation and Window teardown", test_terminal_cancellation_and_window_teardown'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "DnD Window transaction isolation", test_window_transaction_isolation'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "DnD target presentation transitions", test_target_presentation_transitions'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "DnD callback failure cleanup", test_callback_failure_cleanup'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "DnD 100,000 full transaction stress", test_full_transaction_stress'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "DnD same-target motion stress", test_same_target_motion_stress'access);
  end run;

end Tests.DnD;

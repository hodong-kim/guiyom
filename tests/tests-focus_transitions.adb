-- ============================================================================
-- tests-focus_transitions.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Command_Line;
with Ada.Text_IO;
with GNAT.OS_Lib;
with Ada.Real_Time;
with Interfaces;
with System;
with System.Address_To_Access_Conversions;
with Clair.Test.Assertions;
with Guiyom.Events;
with Guiyom.Render_Commands;
with Guiyom.Session;
with Guiyom.Session.Tester;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Presentation;
with Guiyom.Widget.Window.Tester;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.Focus;
with Guiyom.Widget.Focus.Tester;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Tab_View;
with Guiyom.Widget.Text_Field;
with Guiyom.Widget.Text_Field.Tester;
with Guiyom.Text_Input;
with Guiyom.Text_Document;
with Guiyom.Text_Document.Tester;
with Guiyom.Widget.Text_Editor;
with Guiyom.Widget.Text_Editor.Tester;

package body Tests.Focus_Transitions is
  use type Guiyom.Widget.Widget_Access;

  type Focus_Root is new Guiyom.Widget.Object with null record;

  task type Boundary_Probe is
    entry start (root : Guiyom.Widget.Widget_Access);
    entry completed (successful : out Boolean);
  end Boundary_Probe;
  type Boundary_Probe_Access is access all Boundary_Probe;
  task body Boundary_Probe is
    target : Guiyom.Widget.Widget_Access;
    lease : Guiyom.Widget.Lock_Token;
    probe_succeeded : Boolean := False;
  begin
    select
      accept start (root : Guiyom.Widget.Widget_Access) do
        target := root;
      end start;
    or
      terminate;
    end select;
    begin
      target.acquire (lease);
      Guiyom.Widget.release (lease);
      probe_succeeded := True;
    exception
      when others =>
        null;
    end;
    accept completed (successful : out Boolean) do
      successful := probe_succeeded;
    end completed;
  end Boundary_Probe;

  type Callback_State is record
    focus : access Guiyom.Widget.Focus.Context;
    redirect : Guiyom.Widget.Widget_Access := null;
    inspect : Guiyom.Widget.Widget_Access := null;
    reenter : Boolean := False;
    raise_after : Boolean := False;
    secondary_failure : Boolean := False;
    destroy_inspected : Boolean := False;
    destroyed : Boolean := False;
    called : Natural := 0;
    observed_holds : Natural := 0;
    probe : Boundary_Probe_Access := null;
    probe_root : Guiyom.Widget.Widget_Access := null;
    probe_started : Boolean := False;
    probe_completed : Boolean := False;
    probe_successful : Boolean := False;
    root_request_target : Guiyom.Widget.Widget_Access := null;
    root_request_admitted : Boolean := False;
  end record;
  package State_Conversions is new System.Address_To_Access_Conversions
    (Callback_State);

  function redirect_focus
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address)
  return Boolean
  is
    pragma Unreferenced (sender, ev);
    state : constant State_Conversions.Object_Pointer
          := State_Conversions.to_pointer (user_data);
  begin
    state.called := state.called + 1;
    if state.root_request_target /= null then
      Guiyom.Widget.Tester.request_focus_via_root_for_test
        (state.root_request_target, state.root_request_target);
      state.root_request_admitted := state.root_request_target.is_focused;
    end if;
    if state.probe /= null then
      state.probe_started := True;
      state.probe.start (state.probe_root);
      select
        state.probe.completed (state.probe_successful);
        state.probe_completed := True;
      or
        delay 2.0;
      end select;
    end if;
    if state.reenter then
      state.reenter := False;
      state.focus.request_focus (state.redirect);
      if state.inspect /= null then
        state.observed_holds :=
          Guiyom.Widget.Tester.active_reference_count_for_test
            (state.inspect.all);
        if state.destroy_inspected then
          Guiyom.Widget.destroy (state.inspect);
          state.destroyed := True;
        end if;
      end if;
    end if;
    if state.raise_after then
      raise Program_Error with
        (if state.secondary_failure then
          "destination focus fixture"
        else "focus listener fixture");
    end if;
    return False;
  end redirect_focus;

  procedure check_reentry
    (reporter            : in out Clair.Test.Reporter.Context;
     restore_old         : Boolean;
     reenter_on_in       : Boolean := False;
     destroy_destination : Boolean := False)
  is
    root : aliased Focus_Root;
    focus : aliased Guiyom.Widget.Focus.Context;
    first : Guiyom.Widget.Widget_Access := null;
    second : Guiyom.Widget.Widget_Access := null;
    third : Guiyom.Widget.Widget_Access := null;
    observed : Guiyom.Widget.Widget_Access := null;
    state : aliased Callback_State;
    later : aliased Callback_State;
    destination : aliased Callback_State;
    observer_hold : Boolean := False;
    finalized : aliased Natural := 0;
    procedure cleanup is
    begin
      state.reenter     := False;
      state.raise_after := False;
      focus.clear;
      if observed /= null then
        Guiyom.Widget.release_live (observed);
        observed := null;
      end if;
      if observer_hold then
        observer_hold := False;
        declare
          owned : constant Guiyom.Widget.Widget_Access := second;
        begin
          if state.destroyed then
            second := null;
          end if;
          Guiyom.Widget.release_live (owned);
        end;
      end if;
      if first /= null then
        Guiyom.Widget.destroy (first);
      end if;
      if second /= null then
        Guiyom.Widget.destroy (second);
      end if;
      if third /= null then
        Guiyom.Widget.destroy (third);
      end if;
    end cleanup;
  begin
    first := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("A"));
    if destroy_destination then
      second := Guiyom.Widget.Tester.create_probe (finalized'unchecked_access);
      second.set_focusable (True);
    else
      second := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("B"));
    end if;
    third := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("C"));
    root.add_child (first);
    root.add_child (second);
    root.add_child (third);
    focus.request_focus (first);
    observer_hold           := Guiyom.Widget.retain_live (second);
    state.focus             := focus'unchecked_access;
    state.redirect          := (if restore_old then first else third);
    state.inspect           := second;
    state.reenter           := True;
    state.destroy_inspected := destroy_destination;
    if reenter_on_in then
      second.add_listener
        (Guiyom.Events.Focus_In, redirect_focus'access, state'address);
      second.add_listener
        (Guiyom.Events.Focus_In, redirect_focus'access, later'address);
    else
      first.add_listener
        (Guiyom.Events.Focus_Out, redirect_focus'access, state'address);
      first.add_listener
        (Guiyom.Events.Focus_Out, redirect_focus'access, later'address);
      second.add_listener
        (Guiyom.Events.Focus_In, redirect_focus'access, destination'address);
    end if;
    focus.request_focus (second);
    observed := focus.get_focused_widget;
    Clair.Test.Assertions.assert_true
      (reporter,
       observed = state.redirect and then observed.is_focused and then
       (state.destroyed or else not second.is_focused),
       "Reentrant focus redirection must preserve its final target and " &
       "presentation flags.");
    Clair.Test.Assertions.assert_true
      (reporter,
       later.called = 0 and then (reenter_on_in or else destination.called = 0),
       "A superseded transition must not continue old listeners or deliver " &
       "stale destination Focus_In.");
    Clair.Test.Assertions.assert_true
      (reporter, state.observed_holds >= 2,
       "The outer destination delivery must own a hold independent of " &
       "mutable Context.current.");
    cleanup;
    if destroy_destination then
      Clair.Test.Assertions.assert_true
        (reporter, finalized = 1,
         "A destroyed superseded destination must finalize exactly once " &
         "after both delivery and observer holds settle.");
    end if;
  exception
    when others =>
      cleanup;
      raise;
  end check_reentry;

  procedure test_restore_old (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_reentry (reporter, restore_old => True);
  end test_restore_old;

  procedure test_redirect_third
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_reentry (reporter, restore_old => False);
  end test_redirect_third;

  procedure test_redirect_from_in
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_reentry (reporter, restore_old => False, reenter_on_in => True);
  end test_redirect_from_in;

  procedure test_destroy_destination
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_reentry (reporter, restore_old => False, destroy_destination => True);
  end test_destroy_destination;

  procedure test_failure_keeps_committed_focus
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : aliased Focus_Root;
    focus : Guiyom.Widget.Focus.Context;
    first : Guiyom.Widget.Widget_Access := null;
    second : Guiyom.Widget.Widget_Access := null;
    observed : Guiyom.Widget.Widget_Access := null;
    failing : aliased Callback_State;
    destination : aliased Callback_State;
    raised : Boolean := False;
    procedure cleanup is
    begin
      failing.raise_after := False;
      focus.clear;
      if observed /= null then
        Guiyom.Widget.release_live (observed);
        observed := null;
      end if;
      if first /= null then
        Guiyom.Widget.destroy (first);
      end if;
      if second /= null then
        Guiyom.Widget.destroy (second);
      end if;
    end cleanup;
  begin
    first  := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("A"));
    second := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("B"));
    root.add_child (first);
    root.add_child (second);
    focus.request_focus (first);
    failing.raise_after           := True;
    destination.raise_after       := True;
    destination.secondary_failure := True;
    first.add_listener
      (Guiyom.Events.Focus_Out, redirect_focus'access, failing'address);
    second.add_listener
      (Guiyom.Events.Focus_In, redirect_focus'access, destination'address);
    begin
      focus.request_focus (second);
    exception
      when failure : Program_Error =>
        raised := Ada.Exceptions.Exception_Message
          (failure) = "focus listener fixture";
    end;
    observed := focus.get_focused_widget;
    Clair.Test.Assertions.assert_true
      (reporter,
       raised and then observed = second and then second.is_focused and then
       not first.is_focused and then destination.called = 1,
       "A failing old notification must preserve the primary error and " &
       "settle the still-current destination.");
    Guiyom.Widget.release_live (observed);
    observed := null;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test
         (first.all) = 0 and then
       Guiyom.Widget.Tester.active_reference_count_for_test (second.all) = 1,
       "Failure settlement must release both ticket holds and preserve only " &
       "the current Context hold.");
    declare
      use type Interfaces.Unsigned_32;
      use type Guiyom.Widget.Focus_Failure_Category;
      ticket : Guiyom.Widget.Focus_Transition;
    begin
      focus.prepare (first, ticket);
      focus.deliver (ticket);
      Guiyom.Widget.Focus.Tester.settle_carrier_for_test (ticket);
      focus.prepare (second, ticket);
      begin
        focus.deliver (ticket);
      exception
        when Program_Error =>
          null;
      end;
      Guiyom.Widget.Focus.Tester.settle_carrier_for_test (ticket);
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Widget.get_focus_failure_summary (ticket).count = 1 and then
         Guiyom.Widget.get_focus_failure_summary (ticket).phases
           (Guiyom.Widget.Focus_Notification) and then
         Guiyom.Widget.get_focus_failure_summary (ticket).first_category =
           Guiyom.Widget.Focus_Program_Error,
         "Completed carrier must retain its secondary failure summary.");
      focus.prepare (first, ticket);
      Clair.Test.Assertions.assert_true
        (reporter, Guiyom.Widget.get_focus_failure_summary (ticket).count = 0,
         "Fresh admission must reset a reused carrier's diagnostics.");
      focus.deliver (ticket);
      Guiyom.Widget.Focus.Tester.settle_carrier_for_test (ticket);
    exception
      when others =>
        begin
          Guiyom.Widget.Focus.Tester.settle_carrier_for_test (ticket);
        exception
          when others =>
            null;
        end;
        raise;
    end;
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_failure_keeps_committed_focus;

  procedure test_empty_focus_observation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Widget.Focus.Focus_Generation;
    root : aliased Focus_Root;
    focus : Guiyom.Widget.Focus.Context;
    target, observed : Guiyom.Widget.Widget_Access := null;
    initial, focused, cleared, unchanged : Guiyom.Widget.Focus.Focus_Generation;
    current, old_current : Boolean := False;
    procedure capture
      (generation : out Guiyom.Widget.Focus.Focus_Generation;
       old_generation : Guiyom.Widget.Focus.Focus_Generation :=
         Guiyom.Widget.Focus.NO_GENERATION)
    is
      token : Guiyom.Widget.Lock_Token;
    begin
      root.acquire(token);
      begin
        focus.capture_focused_widget(observed, generation);
        current := focus.observation_current_locked(observed, generation);
        old_current := focus.observation_current_locked(null, old_generation);
      exception
        when others => Guiyom.Widget.release(token); raise;
      end;
      Guiyom.Widget.release(token);
    end capture;
    procedure cleanup is
    begin
      if observed /= null then
        declare held : constant Guiyom.Widget.Widget_Access := observed; begin
          observed := null;
          Guiyom.Widget.release_live(held);
        end;
      end if;
      focus.clear;
      if target /= null then Guiyom.Widget.destroy(target); end if;
    end cleanup;
  begin
    capture(initial);
    Clair.Test.Assertions.assert_true
      (reporter, observed = null and then
       initial = Guiyom.Widget.Focus.INITIAL_GENERATION and then
       current and then not old_current,
       "A genuinely empty Focus owner supplies its valid current generation, not NO_GENERATION.");
    target := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create("Focus witness"));
    root.add_child(target);
    focus.request_focus(target);
    capture(focused, initial);
    Clair.Test.Assertions.assert_true
      (reporter, observed = target and then focused /= initial and then
       current and then not old_current,
       "Publishing a focused target retires the prior empty observation.");
    Guiyom.Widget.release_live(observed);
    observed := null;
    focus.clear;
    capture(cleared, initial);
    Clair.Test.Assertions.assert_true
      (reporter, observed = null and then cleared /= initial and then
       cleared /= focused and then current and then not old_current,
       "Empty-to-focused-to-empty cannot revive an earlier empty generation.");
    focus.clear;
    capture(unchanged, cleared);
    Clair.Test.Assertions.assert_true
      (reporter, observed = null and then unchanged = cleared and then
       current and then old_current,
       "Clearing an already empty owner preserves its still-current observation.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_empty_focus_observation;

  procedure test_generation_exhaustion
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Widget.Focus.Focus_Generation;
    root : aliased Focus_Root;
    focus : Guiyom.Widget.Focus.Context;
    first : Guiyom.Widget.Widget_Access := null;
    second : Guiyom.Widget.Widget_Access := null;
    third : Guiyom.Widget.Widget_Access := null;
    observed : Guiyom.Widget.Widget_Access := null;
    raised : Boolean := False;
    generation : Guiyom.Widget.Focus.Focus_Generation;
    procedure cleanup is
    begin
      focus.clear;
      if observed /= null then
        Guiyom.Widget.release_live (observed);
        observed := null;
      end if;
      if first /= null then
        Guiyom.Widget.destroy (first);
      end if;
      if second /= null then
        Guiyom.Widget.destroy (second);
      end if;
      if third /= null then
        Guiyom.Widget.destroy (third);
      end if;
    end cleanup;
  begin
    first  := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("A"));
    second := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("B"));
    third  := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("C"));
    root.add_child (first);
    root.add_child (second);
    root.add_child (third);
    focus.request_focus (first);
    Guiyom.Widget.Focus.Tester.set_generation_for_test
      (focus, Guiyom.Widget.Focus.Focus_Generation'Last - 1);
    focus.request_focus (second);
    begin
      focus.request_focus (third);
    exception
      when Program_Error =>
        raised := True;
    end;
    observed := focus.get_focused_widget;
    Clair.Test.Assertions.assert_true
      (reporter,
       raised and then observed = second and then second.is_focused and then
       not third.is_focused and then
       Guiyom.Widget.Tester.active_reference_count_for_test (third.all) = 0,
       "Focus generation exhaustion must reject before changing destination " &
       "ownership or presentation.");
    Guiyom.Widget.release_live (observed);
    observed := null;
    focus.clear;
    declare
      remaining : constant Guiyom.Widget.Widget_Access
                := focus.get_focused_widget;
    begin
      if remaining /= null then
        Guiyom.Widget.release_live (remaining);
      end if;
      Clair.Test.Assertions.assert_true
        (reporter,
         remaining = null and then not second.is_focused and then
         Guiyom.Widget.Tester.active_reference_count_for_test (second.all) = 0,
         "The final generation must still permit terminal focus retirement " &
         "and release its current hold.");
    end;
    focus.capture_focused_widget(observed, generation);
    Clair.Test.Assertions.assert_true
      (reporter, observed = null and then
       generation = Guiyom.Widget.Focus.Focus_Generation'Last,
       "Terminal empty capture preserves the exhausted nonwrapping generation.");
    raised := False;
    begin
      focus.request_focus (first);
    exception
      when Program_Error =>
        raised := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, raised,
       "Terminal retirement must never wrap the focus generation or readmit " &
       "a non-null target.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_generation_exhaustion;

  procedure test_rejected_destination_preserves_focus
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Widget.Focus.Focus_Generation;
    root : aliased Focus_Root;
    focus : Guiyom.Widget.Focus.Context;
    first : Guiyom.Widget.Widget_Access := null;
    rejected : Guiyom.Widget.Widget_Access := null;
    observed : Guiyom.Widget.Widget_Access := null;
    before : Guiyom.Widget.Focus.Focus_Generation;
    after : Guiyom.Widget.Focus.Focus_Generation;
    retained : Boolean := False;
    retired : Boolean := False;
    finalized : aliased Natural := 0;
    procedure cleanup is
    begin
      focus.clear;
      if observed /= null then
        Guiyom.Widget.release_live (observed);
        observed := null;
      end if;
      if retained then
        retained := False;
        declare
          owned : constant Guiyom.Widget.Widget_Access := rejected;
        begin
          if retired then
            rejected := null;
          end if;
          Guiyom.Widget.release_live (owned);
        end;
      end if;
      if first /= null then
        Guiyom.Widget.destroy (first);
      end if;
      if rejected /= null then
        Guiyom.Widget.destroy (rejected);
      end if;
    end cleanup;
  begin
    first    := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("A"));
    rejected := Guiyom.Widget.Tester.create_probe (finalized'unchecked_access);
    rejected.set_focusable (True);
    root.add_child (first);
    root.add_child (rejected);
    focus.request_focus (first);
    focus.capture_focused_widget (observed, before);
    Guiyom.Widget.release_live (observed);
    observed := null;
    retained := Guiyom.Widget.retain_live (rejected);
    declare
      victim : Guiyom.Widget.Widget_Access := rejected;
    begin
      Guiyom.Widget.destroy (victim);
      retired := True;
    end;
    focus.request_focus (rejected);
    declare
      current : Guiyom.Widget.Widget_Access;
    begin
      focus.capture_focused_widget (current, after);
      if current /= null then
        Guiyom.Widget.release_live (current);
      end if;
      Clair.Test.Assertions.assert_true
        (reporter,
         current = first and then first.is_focused and then
         before = after and then
         Guiyom.Widget.Tester.active_reference_count_for_test
           (rejected.all) = 1,
         "A non-null retired destination must reject admission without " &
         "clearing focus, advancing generation, or keeping another hold.");
    end;
    cleanup;
    Clair.Test.Assertions.assert_true
      (reporter, finalized = 1,
       "The rejected retired destination must settle only its caller-owned " &
       "observation hold.");
  exception
    when others =>
      cleanup;
      raise;
  end test_rejected_destination_preserves_focus;

  procedure test_activation_preflight_preserves_focus
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Widget.Focus.Focus_Generation;
    root : aliased Focus_Root;
    focus : Guiyom.Widget.Focus.Context;
    first : Guiyom.Widget.Widget_Access := null;
    destination : Guiyom.Widget.Widget_Access := null;
    observed : Guiyom.Widget.Widget_Access := null;
    field : Guiyom.Widget.Text_Field.Text_Field_Access;
    before : Guiyom.Widget.Focus.Focus_Generation;
    after : Guiyom.Widget.Focus.Focus_Generation;
    failed : Boolean := False;
    procedure cleanup is
    begin
      focus.clear;
      if observed /= null then
        Guiyom.Widget.release_live (observed);
        observed := null;
      end if;
      if first /= null then
        Guiyom.Widget.destroy (first);
      end if;
      if destination /= null then
        Guiyom.Widget.destroy (destination);
      end if;
    end cleanup;
  begin
    first       := Guiyom.Widget.Widget_Access(
      Guiyom.Widget.Button.create ("A"));
    field       := Guiyom.Widget.Text_Field.create ("B");
    destination := Guiyom.Widget.Widget_Access(field);
    root.add_child (first);
    root.add_child (destination);
    focus.request_focus (first);
    focus.capture_focused_widget (observed, before);
    Guiyom.Widget.release_live (observed);
    observed := null;
    Guiyom.Widget.Text_Field.Tester.set_next_activation_epoch_for_test
      (field.all, Guiyom.Text_Input.Activation_Epoch'Last);
    begin
      focus.request_focus (destination);
    exception
      when Program_Error =>
        failed := True;
    end;
    declare
      current : Guiyom.Widget.Widget_Access;
    begin
      focus.capture_focused_widget (current, after);
      if current /= null then
        Guiyom.Widget.release_live (current);
      end if;
      Clair.Test.Assertions.assert_true
        (reporter,
         failed and then current = first and then before = after and then
         first.is_focused and then not destination.is_focused and then
         Guiyom.Widget.Tester.active_reference_count_for_test
           (destination.all) = 0,
         "Destination activation exhaustion must reject before Window focus, " &
         "old presentation, or ownership changes.");
    end;
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_activation_preflight_preserves_focus;

  procedure test_destroyed_current_releases_hold
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Widget.Focus.Focus_Generation;
    observed : Guiyom.Widget.Widget_Access := null;
    generation : Guiyom.Widget.Focus.Focus_Generation;
    focus : Guiyom.Widget.Focus.Context;
    target : Guiyom.Widget.Widget_Access := null;
    finalized : aliased Natural := 0;
    reclaimed : aliased Natural := 0;
  begin
    target := Guiyom.Widget.Tester.create_reclaim_probe
      (finalized'unchecked_access, reclaimed'unchecked_access);
    target.set_focusable (True);
    focus.request_focus (target);
    Guiyom.Widget.destroy (target);
    Clair.Test.Assertions.assert_true
      (reporter, finalized = 1 and then reclaimed = 0,
       "Context must preserve the destroyed target storage until its exact " &
       "hold settles.");
    focus.capture_focused_widget(observed, generation);
    Clair.Test.Assertions.assert_true
      (reporter, observed = null and then
       generation = Guiyom.Widget.Focus.NO_GENERATION and then reclaimed = 0,
       "A current but logically destroyed target cannot be retained or misreported as a valid empty owner.");
    focus.clear;
    focus.capture_focused_widget(observed, generation);
    Clair.Test.Assertions.assert_true
      (reporter, observed = null and then generation /= Guiyom.Widget.Focus.NO_GENERATION,
       "Explicit retirement restores a valid empty observation after failed target retain.");
    Clair.Test.Assertions.assert_true
      (reporter, finalized = 1 and then reclaimed = 1,
       "Standalone clear must release a destroyed current target without " &
       "requiring Alive admission.");
  exception
    when others =>
      if observed /= null then
        Guiyom.Widget.release_live(observed);
        observed := null;
      end if;
      focus.clear;
      if target /= null then
        Guiyom.Widget.destroy (target);
      end if;
      raise;
  end test_destroyed_current_releases_hold;

  procedure test_local_revision_exhaustion
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Interfaces.Unsigned_64;
    focus : Guiyom.Widget.Focus.Context;
    target : Guiyom.Widget.Widget_Access := null;
    entered : aliased Callback_State;
    departed : aliased Callback_State;
    rejected : Boolean := False;
    procedure cleanup is
    begin
      focus.clear;
      if target /= null then
        Guiyom.Widget.destroy (target);
      end if;
    end cleanup;
  begin
    target := Guiyom.Widget.Widget_Access(
      Guiyom.Widget.Button.create ("terminal"));
    target.add_listener
      (Guiyom.Events.Focus_In, redirect_focus'access, entered'address);
    target.add_listener
      (Guiyom.Events.Focus_Out, redirect_focus'access, departed'address);
    Guiyom.Widget.Tester.set_focus_revision_for_test
      (target.all, Interfaces.Unsigned_64'Last - 2);
    focus.request_focus (target);
    Clair.Test.Assertions.assert_true
      (reporter, target.is_focused and then entered.called = 1,
       "The final admissible local revision must deliver its exact Focus_In " &
       "once.");
    focus.clear;
    Clair.Test.Assertions.assert_true
      (reporter,
       not target.is_focused and then departed.called = 0 and then
       Guiyom.Widget.Tester.active_reference_count_for_test (target.all) = 0,
       "Terminal local revision must retire logical focus and ownership " &
       "while suppressing stale notifications.");
    begin
      focus.request_focus (target);
    exception
      when Program_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then not target.is_focused and then
       entered.called = 1 and then
       Guiyom.Widget.Tester.active_reference_count_for_test (target.all) = 0,
       "Exhausted local notification authority must reject reactivation " &
       "without wrapping or retaining a target.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_local_revision_exhaustion;

  procedure check_foreign_boundary
    (reporter    : in out Clair.Test.Reporter.Context;
     same_target : Boolean)
  is
    use type Guiyom.Widget.Focus.Focus_Generation;
    first_root : aliased Focus_Root;
    second_root : aliased Focus_Root;
    focus : Guiyom.Widget.Focus.Context;
    first : Guiyom.Widget.Widget_Access := null;
    second : Guiyom.Widget.Widget_Access := null;
    observed : Guiyom.Widget.Widget_Access := null;
    before : Guiyom.Widget.Focus.Focus_Generation;
    after : Guiyom.Widget.Focus.Focus_Generation;
    completed_while_held : Boolean := False;
    worker_failed : Boolean := False;
    procedure cleanup is
    begin
      focus.clear;
      if observed /= null then
        Guiyom.Widget.release_live (observed);
        observed := null;
      end if;
      if first /= null then
        Guiyom.Widget.destroy (first);
      end if;
      if second /= null then
        Guiyom.Widget.destroy (second);
      end if;
    end cleanup;
  begin
    first  := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("A"));
    second := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("B"));
    first_root.add_child (first);
    second_root.add_child (second);
    focus.request_focus ((if same_target then second else first));
    focus.capture_focused_widget (observed, before);
    Guiyom.Widget.release_live (observed);
    observed := null;
    declare
      protected completion is
        procedure finish (failed : Boolean);
        entry wait (failed : out Boolean);
      private
        done : Boolean := False;
        error : Boolean := False;
      end completion;
      protected body completion is
        procedure finish (failed : Boolean) is
        begin
          error := failed;
          done  := True;
        end finish;
        entry wait (failed : out Boolean) when done is
        begin
          failed := error;
        end wait;
      end completion;
      task requester is
        entry start;
      end requester;
      task body requester is
        lease : Guiyom.Widget.Lock_Token;
        locked : Boolean := False;
      begin
        select
          accept start;
        or
          terminate;
        end select;
        first_root.acquire (lease);
        locked := True;
        focus.request_focus
          (second, indicator_policy => Guiyom.Widget.Hide_Indicator,
           expected_boundary => first_root'unchecked_access);
        locked := False;
        Guiyom.Widget.release (lease);
        completion.finish (False);
      exception
        when others =>
          if locked then
            begin
              Guiyom.Widget.release (lease);
            exception
              when others =>
                null;
            end;
          end if;
          completion.finish (True);
      end requester;
      foreign_lease : Guiyom.Widget.Lock_Token;
      foreign_locked : Boolean := False;
    begin
      second_root.acquire (foreign_lease);
      foreign_locked := True;
      requester.start;
      select
        completion.wait (worker_failed);
        completed_while_held := True;
      or
        delay 2.0;
      end select;
      -- Always release the foreign boundary before assertions/task joining.
      foreign_locked := False;
      Guiyom.Widget.release (foreign_lease);
      completion.wait (worker_failed);
    exception
      when others =>
        if foreign_locked then
          Guiyom.Widget.release (foreign_lease);
        end if;
        raise;
    end;
    focus.capture_focused_widget (observed, after);
    Clair.Test.Assertions.assert_true
      (reporter,
       completed_while_held and then not worker_failed and then
       before = after and then
       observed = (if same_target then second else first),
       "Foreign destination admission and same-target refresh must finish " &
       "while that boundary remains held, without changing Context.");
    if same_target then
      Clair.Test.Assertions.assert_true
        (reporter, second.is_focus_visible,
         "A wrong-boundary same-target refresh must preserve its " &
         "presentation.");
    end if;
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end check_foreign_boundary;

  procedure test_foreign_destination
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_foreign_boundary (reporter, same_target => False);
  end test_foreign_destination;

  procedure test_foreign_same_target
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_foreign_boundary (reporter, same_target => True);
  end test_foreign_same_target;

  procedure test_root_notification_releases_boundary
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : Guiyom.Widget.Widget_Access := null;
    first : Guiyom.Widget.Widget_Access := null;
    second : Guiyom.Widget.Widget_Access := null;
    probe : aliased Boundary_Probe;
    state : aliased Callback_State;
    procedure join_probe is
    begin
      if state.probe_started and then not state.probe_completed then
        probe.completed (state.probe_successful);
        state.probe_completed := True;
      end if;
    end join_probe;
    procedure cleanup is
    begin
      join_probe;
      state.probe := null;
      if first /= null then
        Guiyom.Widget.destroy (first);
      end if;
      if second /= null then
        Guiyom.Widget.destroy (second);
      end if;
      if root /= null then
        Guiyom.Widget.destroy (root);
      end if;
    end cleanup;
  begin
    root   := Guiyom.Widget.Tester.create_root_endpoint_probe;
    first  := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("A"));
    second := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("B"));
    root.add_child (first);
    root.add_child (second);
    Guiyom.Widget.Tester.request_root_probe_focus_for_test (root, first);
    state.probe      := probe'unchecked_access;
    state.probe_root := root;
    first.add_listener
      (Guiyom.Events.Focus_Out, redirect_focus'access, state'address);
    Guiyom.Widget.Tester.request_root_probe_focus_for_test (root, second);
    declare
      completed_during_callback : constant Boolean := state.probe_completed;
    begin
      join_probe;
      Clair.Test.Assertions.assert_true
        (reporter,
         state.called = 1 and then completed_during_callback and then
         state.probe_successful,
         "Another task must acquire the exact root boundary while the focus " &
         "listener is still running.");
    end;
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_root_notification_releases_boundary;

  procedure test_focused_child_detach_retires_owner
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first_root : Guiyom.Widget.Widget_Access := null;
    second_root : Guiyom.Widget.Widget_Access := null;
    first : Guiyom.Widget.Widget_Access := null;
    second : Guiyom.Widget.Widget_Access := null;
    procedure cleanup is
    begin
      if first /= null then
        Guiyom.Widget.destroy (first);
      end if;
      if second /= null then
        Guiyom.Widget.destroy (second);
      end if;
      if first_root /= null then
        Guiyom.Widget.destroy (first_root);
      end if;
      if second_root /= null then
        Guiyom.Widget.destroy (second_root);
      end if;
    end cleanup;
  begin
    first_root  := Guiyom.Widget.Tester.create_root_endpoint_probe;
    second_root := Guiyom.Widget.Tester.create_root_endpoint_probe;
    first       := Guiyom.Widget.Widget_Access(
      Guiyom.Widget.Button.create ("A"));
    second      := Guiyom.Widget.Widget_Access(
      Guiyom.Widget.Button.create ("B"));
    first_root.add_child (first);
    first_root.add_child (second);
    Guiyom.Widget.Tester.request_root_probe_focus_for_test (first_root, first);
    second_root.add_child (first);
    Clair.Test.Assertions.assert_true
      (reporter,
       not first.is_focused and then
       Guiyom.Widget.Tester.active_reference_count_for_test (first.all) = 0,
       "Reparenting must retire the old Context hold before publishing " &
       "another boundary.");
    Guiyom.Widget.Tester.request_root_probe_focus_for_test (first_root, second);
    Clair.Test.Assertions.assert_true
      (reporter, second.is_focused,
       "The old root must admit another target after focused-child " &
       "reparenting.");
    Guiyom.Widget.destroy (second);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.active_reference_count_for_test
         (first_root.all) = 0,
       "Destroying a focused child must settle closing-child retirement " &
       "without stranding a root carrier.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_focused_child_detach_retires_owner;

  type Receipt_Change is (Show_Prepared, Hide_Then_Show, Disable_Then_Enable);

  procedure check_focus_receipt
    (reporter : in out Clair.Test.Reporter.Context;
     change   : Receipt_Change)
  is
    root : Guiyom.Widget.Widget_Access := null;
    target : Guiyom.Widget.Widget_Access := null;
    transition : Guiyom.Widget.Focus_Transition;
    entered : aliased Callback_State;
    procedure cleanup is
    begin
      Guiyom.Widget.complete_focus_transition
        (transition, suppress_failure => True);
      if target /= null then
        Guiyom.Widget.destroy (target);
      end if;
      if root /= null then
        Guiyom.Widget.destroy (root);
      end if;
    end cleanup;
  begin
    root   := Guiyom.Widget.Tester.create_root_endpoint_probe;
    target := Guiyom.Widget.Widget_Access(
      Guiyom.Widget.Button.create ("receipt"));
    root.add_child (target);
    target.add_listener
      (Guiyom.Events.Focus_In, redirect_focus'access, entered'address);
    if change = Show_Prepared then
      target.set_visible (False);
    end if;
    Guiyom.Widget.Tester.prepare_root_probe_focus_for_test
      (root, target, transition);
    case change is
      when Show_Prepared =>
        target.set_visible (True);
      when Hide_Then_Show =>
        target.set_visible (False);
        target.set_visible (True);
      when Disable_Then_Enable =>
        target.set_enabled (False);
        target.set_enabled (True);
    end case;
    Guiyom.Widget.complete_focus_transition (transition);
    Clair.Test.Assertions.assert_true
      (reporter, entered.called = (if change = Show_Prepared then 1 else 0),
       "Showing a prepared target must deliver once, while hide/disable " &
       "followed by activation must never revive a retired receipt.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end check_focus_receipt;

  procedure test_show_prepared_receipt
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_focus_receipt (reporter, Show_Prepared);
  end test_show_prepared_receipt;
  procedure test_hide_show_stale_receipt
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_focus_receipt (reporter, Hide_Then_Show);
  end test_hide_show_stale_receipt;
  procedure test_disable_enable_stale_receipt
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_focus_receipt (reporter, Disable_Then_Enable);
  end test_disable_enable_stale_receipt;

  procedure test_parent_pin_retirement_race
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Ada.Real_Time.Time;
    old_parent : Guiyom.Widget.Widget_Access := null;
    new_parent : Guiyom.Widget.Widget_Access := null;
    child : Guiyom.Widget.Widget_Access := null;
    parent_finalized : aliased Natural := 0;
    parent_reclaimed : aliased Natural := 0;
    child_finalized : aliased Natural := 0;
    child_reclaimed : aliased Natural := 0;
    bridge_observed : Boolean := False;
    rejected : Boolean := False;
    failed : Boolean := False;
    procedure cleanup is
    begin
      if child /= null then
        Guiyom.Widget.destroy (child);
      end if;
      if old_parent /= null then
        Guiyom.Widget.destroy (old_parent);
      end if;
      if new_parent /= null then
        Guiyom.Widget.destroy (new_parent);
      end if;
    end cleanup;
  begin
    old_parent := Guiyom.Widget.Tester.create_reclaim_probe
      (parent_finalized'unchecked_access, parent_reclaimed'unchecked_access);
    child := Guiyom.Widget.Tester.create_reclaim_probe
      (child_finalized'unchecked_access, child_reclaimed'unchecked_access);
    new_parent := Guiyom.Widget.Tester.create_root_endpoint_probe;
    Guiyom.Widget.Tester.initialize_lock_boundary_for_test (child.all);
    old_parent.add_child (child);
    declare
      task reparent is
        entry start;
        entry completed
          (was_rejected       : out Boolean;
           unexpected_failure : out Boolean);
      end reparent;
      task body reparent is
        candidate : Guiyom.Widget.Widget_Access;
        destination : Guiyom.Widget.Widget_Access;
        rejection : Boolean := False;
        error : Boolean := False;
      begin
        select
          accept start do
            candidate   := child;
            destination := new_parent;
          end start;
        or
          terminate;
        end select;
        begin
          destination.add_child (candidate);
        exception
          when Program_Error =>
            rejection := True;
          when others =>
            error := True;
        end;
        accept completed
          (was_rejected       : out Boolean;
           unexpected_failure : out Boolean) do
          was_rejected       := rejection;
          unexpected_failure := error;
        end completed;
      end reparent;
      lease : Guiyom.Widget.Lock_Token;
      locked : Boolean := False;
      started : Boolean := False;
      joined : Boolean := False;
      deadline : Ada.Real_Time.Time;
    begin
      old_parent.acquire (lease);
      locked := True;
      reparent.start;
      started  := True;
      deadline := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (2);
      loop
        -- Own lease + exact storage bridge + blocked retain admission lease.
        bridge_observed :=
          Guiyom.Widget.Tester.boundary_lease_pin_count_for_test
            (old_parent.all) >= 3;
        exit when bridge_observed or else Ada.Real_Time.Clock >= deadline;
        delay 0.001;
      end loop;
      if bridge_observed then
        -- The child has an independent LCBS. Teardown must acquire it while
        -- reparent admission waits only on the parent's boundary.
        child := null;
        Guiyom.Widget.destroy (old_parent);
      end if;
      locked := False;
      Guiyom.Widget.release (lease);
      reparent.completed (rejected, failed);
      joined := True;
    exception
      when others =>
        if locked then
          locked := False;
          begin
            Guiyom.Widget.release (lease);
          exception
            when others =>
              null;
          end;
        end if;
        if started and then not joined then
          reparent.completed (rejected, failed);
        end if;
        raise;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       bridge_observed and then rejected and then not failed and then
       parent_finalized = 1 and then parent_reclaimed = 1 and then
       child_finalized = 1 and then child_reclaimed = 1,
       "Retirement between the parent storage pin and live retain must " &
       "reject reparenting without child-to-parent lock inversion or " &
       "stranded storage.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_parent_pin_retirement_race;

  procedure test_public_window_focus_rejects_outer_lease
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    root : Guiyom.Widget.Widget_Access := null;
    first : Guiyom.Widget.Widget_Access := null;
    second : Guiyom.Widget.Widget_Access := null;
    lease : Guiyom.Widget.Lock_Token;
    locked : Boolean := False;
    request_rejected : Boolean := False;
    traversal_rejected : Boolean := False;
    procedure cleanup is
    begin
      if locked then
        locked := False;
        Guiyom.Widget.release (lease);
      end if;
      if root /= null then
        declare
          owned : constant Guiyom.Widget.Widget_Access := root;
        begin
          root := null;
          Guiyom.Widget.release_live (owned);
        end;
      end if;
      if first /= null then
        Guiyom.Widget.destroy (first);
      end if;
      if second /= null then
        Guiyom.Widget.destroy (second);
      end if;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if initialized then
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window      := Guiyom.Widget.Window.create
      (session'unchecked_access, (width => 100, height => 80), "Focus guard");
    first  := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("A"));
    second := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create ("B"));
    window.add_child (first);
    window.add_child (second);
    window.request_widget_focus (first);
    root := Guiyom.Widget.Window.Tester.retain_widget_for_test (window);
    root.acquire (lease);
    locked := True;
    begin
      window.request_widget_focus (second);
    exception
      when Program_Error =>
        request_rejected := True;
    end;
    begin
      Guiyom.Widget.Window.Presentation.advance_focus_within
        (window, root, Guiyom.Widget.Focus.Next);
    exception
      when Program_Error =>
        traversal_rejected := True;
    end;
    locked := False;
    Guiyom.Widget.release (lease);
    Clair.Test.Assertions.assert_true
      (reporter,
       request_rejected and then traversal_rejected and then
       first.is_focused and then not second.is_focused,
       "Public focus entry with a pre-held Window lease must reject before " &
       "focus or callback publication.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_public_window_focus_rejects_outer_lease;

  procedure test_old_projection_retry_preserves_new_activation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Interfaces.Unsigned_64;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    first_window : Guiyom.Widget.Window.Handle
                 := Guiyom.Widget.Window.NULL_HANDLE;
    second_window : Guiyom.Widget.Window.Handle
                  := Guiyom.Widget.Window.NULL_HANDLE;
    first_root : Guiyom.Widget.Widget_Access := null;
    target : Guiyom.Widget.Widget_Access := null;
    finalized : aliased Natural := 0;
    reclaimed : aliased Natural := 0;
    activated : aliased Natural := 0;
    deactivated : aliased Natural := 0;
    first_epoch : Interfaces.Unsigned_64;
    second_epoch : Interfaces.Unsigned_64;
    raised : Boolean := False;
    focus_in : aliased constant Guiyom.Events.Event
             := (kind => Guiyom.Events.Focus_In, others => <>);
    procedure cleanup is
    begin
      if first_root /= null then
        declare
          owned : constant Guiyom.Widget.Widget_Access := first_root;
        begin
          first_root := null;
          Guiyom.Widget.release_live (owned);
        end;
      end if;
      if target /= null then
        Guiyom.Widget.destroy (target);
      end if;
      if not second_window.is_null then
        Guiyom.Widget.Window.destroy (second_window);
      end if;
      if not first_window.is_null then
        Guiyom.Widget.Window.destroy (first_window);
      end if;
      if initialized then
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized  := True;
    first_window := Guiyom.Widget.Window.create
      (session'unchecked_access, (width => 100, height => 80),
       "Old focus projection");
    second_window := Guiyom.Widget.Window.create
      (session'unchecked_access, (width => 100, height => 80),
       "New focus projection");
    target := Guiyom.Widget.Tester.create_focus_projection_probe
      (finalized'unchecked_access, reclaimed'unchecked_access,
       activated'unchecked_access, deactivated'unchecked_access);
    first_window.add_child (target);
    first_window.request_widget_focus (target);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (first_window, Guiyom.Events.Focus_In, focus_in'access);
    first_epoch := Guiyom.Widget.Tester.projection_activation_for_test
      (target.all);
    Guiyom.Widget.Tester.fail_next_projection_retirement_for_test (target.all);
    begin
      first_window.request_widget_focus (null);
    exception
      when Program_Error =>
        raised := True;
    end;
    second_window.add_child (target);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (second_window, Guiyom.Events.Focus_In, focus_in'access);
    second_window.request_widget_focus (target);
    second_epoch := Guiyom.Widget.Tester.projection_activation_for_test
      (target.all);
    first_root   := Guiyom.Widget.Window.Tester.retain_widget_for_test
      (first_window);
    Guiyom.Widget.Tester.reconcile_text_focus_for_test (first_root.all);
    for iteration in 1 .. 32 loop
      Guiyom.Widget.Tester.reconcile_text_focus_for_test (target.all);
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       raised and then first_epoch /= 0 and then
       second_epoch /= first_epoch and then
       Guiyom.Widget.Tester.projection_activation_for_test
         (target.all) = second_epoch and then
       activated = 2 and then deactivated = 1 and then
       target.is_focused and then
       Guiyom.Widget.Tester.active_reference_count_for_test (target.all) = 2,
       "An old post-deactivation retry must consume only its exact epoch; " &
       "unchanged reconciliation must neither deactivate nor retain the new " &
       "projection again.");
    cleanup;
    Clair.Test.Assertions.assert_true
      (reporter, finalized = 1 and then reclaimed = 1,
       "Both projection owners and repeated reconciliation must release the " &
       "final Widget storage exactly once.");
  exception
    when others =>
      cleanup;
      raise;
  end test_old_projection_retry_preserves_new_activation;

  procedure check_closing_activation
    (reporter    : in out Clair.Test.Reporter.Context;
     editor_kind : Boolean)
  is
    use type Guiyom.Text_Input.Activation_Epoch;
    use type Guiyom.Text_Input.Status;
    use type Guiyom.Text_Document.Status;
    document : Guiyom.Text_Document.Context;
    document_status : Guiyom.Text_Document.Status;
    target : Guiyom.Widget.Widget_Access := null;
    first_epoch : Guiyom.Text_Input.Activation_Epoch
                := Guiyom.Text_Input.NO_ACTIVATION;
    second_epoch : Guiyom.Text_Input.Activation_Epoch
                 := Guiyom.Text_Input.NO_ACTIVATION;
    remaining : Guiyom.Text_Input.Activation_Epoch
              := Guiyom.Text_Input.NO_ACTIVATION;
    entered : aliased Callback_State;
    snapshot : Guiyom.Text_Input.Snapshot;
    status : Guiyom.Text_Input.Status;
    focus_in : aliased constant Guiyom.Events.Event
             := (kind => Guiyom.Events.Focus_In, others => <>);
    focus_out : aliased constant Guiyom.Events.Event
              := (kind => Guiyom.Events.Focus_Out, others => <>);
    function provider_active return Boolean is
    begin
      if editor_kind then
        return Guiyom.Widget.Text_Editor.Tester.provider_focused_for_test
          (Guiyom.Widget.Text_Editor.Object(target.all));
      end if;
      return Guiyom.Widget.Text_Field.Tester.provider_focused_for_test
        (Guiyom.Widget.Text_Field.Object(target.all));
    end provider_active;
    procedure cleanup is
    begin
      if target /= null then
        Guiyom.Widget.destroy (target);
      end if;
      Guiyom.Text_Document.close (document);
    end cleanup;
  begin
    if editor_kind then
      Guiyom.Text_Document.Tester.open_synthetic
        (document, 4096, "a", False, document_status);
      if document_status /= Guiyom.Text_Document.Success then
        raise Program_Error;
      end if;
      target := Guiyom.Widget.Widget_Access(
        Guiyom.Widget.Text_Editor.create (document));
    else
      target := Guiyom.Widget.Widget_Access(
        Guiyom.Widget.Text_Field.create ("abc"));
    end if;
    target.add_listener
      (Guiyom.Events.Focus_In, redirect_focus'access, entered'address);
    target.dispatch_event (Guiyom.Events.Focus_In, focus_in'access);
    first_epoch := Guiyom.Widget.Tester.invoke_text_focus_for_test
      (target, True, Guiyom.Text_Input.NO_ACTIVATION);
    target.dispatch_event (Guiyom.Events.Focus_Out, focus_out'access);
    target.dispatch_event (Guiyom.Events.Focus_In, focus_in'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       first_epoch /= Guiyom.Text_Input.NO_ACTIVATION and then
       not target.is_focused and then entered.called = 1 and then
       provider_active,
       "A fresh Focus_In must remain unadmitted while the old native " &
       "activation is closing.");
    if not editor_kind then
      Guiyom.Widget.Text_Field.Tester.capture_native_text_snapshot_for_test
        (Guiyom.Widget.Text_Field.Object(target.all), snapshot, status,
         require_focus => False);
      Clair.Test.Assertions.assert_true
        (reporter,
         status = Guiyom.Text_Input.Applied and then
         snapshot.activation_epoch = first_epoch,
         "Closing Cim snapshot callbacks must retain their exact old " &
         "activation.");
    end if;
    remaining := Guiyom.Widget.Tester.invoke_text_focus_for_test
      (target, False, first_epoch);
    Clair.Test.Assertions.assert_true
      (reporter,
       remaining = Guiyom.Text_Input.NO_ACTIVATION and then not provider_active,
       "Exact closing provider retirement must complete before a new " &
       "activation is admitted.");
    target.dispatch_event (Guiyom.Events.Focus_In, focus_in'access);
    second_epoch := Guiyom.Widget.Tester.invoke_text_focus_for_test
      (target, True, Guiyom.Text_Input.NO_ACTIVATION);
    remaining := Guiyom.Widget.Tester.invoke_text_focus_for_test
      (target, False, first_epoch);
    Clair.Test.Assertions.assert_true
      (reporter,
       second_epoch /= first_epoch and then
       second_epoch /= Guiyom.Text_Input.NO_ACTIVATION and then
       remaining = Guiyom.Text_Input.NO_ACTIVATION and then
       provider_active and then target.is_focused and then entered.called = 2,
       "An obsolete provider cleanup must not deactivate a newly admitted " &
       "editor activation.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end check_closing_activation;

  procedure test_field_closing_activation
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_closing_activation (reporter, False);
  end test_field_closing_activation;
  procedure test_editor_closing_activation
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_closing_activation (reporter, True);
  end test_editor_closing_activation;

  type Cross_Window_State is record
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    target : Guiyom.Widget.Widget_Access := null;
    called : Natural := 0;
    timestamp : Long_Long_Integer := 0;
    sequence_id : Interfaces.Unsigned_64 := 0;
  end record;
  package Cross_Window_Conversions is new System.Address_To_Access_Conversions
    (Cross_Window_State);

  function move_editor_on_focus
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address)
  return Boolean
  is
    pragma Unreferenced (sender);
    state : constant Cross_Window_Conversions.Object_Pointer
          := Cross_Window_Conversions.To_Pointer (user_data);
  begin
    -- One requested transfer. Later fixture teardown must not try to reattach
    -- the editor to the destination Window whose admission has just closed.
    if state.called /= 0 then
      return False;
    end if;
    state.called := state.called + 1;
    if ev /= null then
      state.timestamp   := ev.timestamp;
      state.sequence_id := ev.sequence_id;
    end if;
    state.window.add_child (state.target);
    state.window.request_widget_focus (state.target);
    return False;
  end move_editor_on_focus;

  type Handoff_Kind is (Page_Detach, Native_Deactivation, Window_Destruction);

  procedure check_cross_window_fallback
    (reporter    : in out Clair.Test.Reporter.Context;
     editor_kind : Boolean;
     handoff     : Handoff_Kind := Page_Detach;
     hold_editor_work : Boolean := False)
  is
    use type Guiyom.Text_Document.Status;
    use type Interfaces.Unsigned_64;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    document : Guiyom.Text_Document.Context;
    document_status : Guiyom.Text_Document.Status;
    first_window : Guiyom.Widget.Window.Handle
                 := Guiyom.Widget.Window.NULL_HANDLE;
    second_window : Guiyom.Widget.Window.Handle
                  := Guiyom.Widget.Window.NULL_HANDLE;
    tabs : Guiyom.Widget.Tab_View.Tab_View_Access := null;
    target : Guiyom.Widget.Widget_Access := null;
    state : aliased Cross_Window_State;
    references_before_focus : Natural := 0;
    paused : Boolean := False;
    drain_observed : Boolean := False;
    focus_in : aliased constant Guiyom.Events.Event
             := (kind => Guiyom.Events.Focus_In, others => <>);
    focus_out : aliased constant Guiyom.Events.Event
              := (kind        => Guiyom.Events.Focus_Out,
                  timestamp   => 123456,
                  presentation_revision => 0,
                  sequence_id => 789,
                  others      => <>);
    function provider_active return Boolean is
    begin
      if editor_kind then
        return Guiyom.Widget.Text_Editor.Tester.provider_focused_for_test
          (Guiyom.Widget.Text_Editor.Object(target.all));
      end if;
      return Guiyom.Widget.Text_Field.Tester.provider_focused_for_test
        (Guiyom.Widget.Text_Field.Object(target.all));
    end provider_active;
    procedure drain_admitted_work is
    begin
      if not initialized then
        return;
      end if;
      -- Worker idleness alone does not consume completed items or their
      -- Session credit. Keep every fixture owner until all receipts settle.
      loop
        exit when
          Guiyom.Session.Tester.blocking_work_is_idle_for_test (session)
          and then
          Guiyom.Session.Tester.blocking_work_outstanding_for_test (session) = 0
          and then
          Guiyom.Session.Tester.blocking_completed_count_for_test (session) = 0;
        if hold_editor_work and then paused then
          if target = null or else second_window.is_null or else
             not Guiyom.Text_Document.is_open (document) or else
             Guiyom.Widget.Tester.active_reference_count_for_test
               (target.all) <= references_before_focus
          then
            raise Program_Error with
              "Focus cleanup drain discarded a borrowed fixture owner";
          end if;
          drain_observed := True;
          Guiyom.Widget.Text_Editor.Tester.resume_viewport_staging_for_test
            (Guiyom.Widget.Text_Editor.Object(target.all));
          paused := False;
          Ada.Text_IO.Put_Line
            ("Focus cleanup probe: drain retained fixture owners before " &
             "releasing the real worker");
        end if;
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test
          (session);
        -- Never expire an internal wait and unwind borrowed stack storage.
        -- The isolated probe/full-suite supervisor bounds broken liveness.
        delay 0.001;
      end loop;
    end drain_admitted_work;

    procedure cleanup
    is
      parent : Guiyom.Widget.Widget_Access;
      tab_widget : Guiyom.Widget.Widget_Access
                 := Guiyom.Widget.Widget_Access(tabs);
    begin
      drain_admitted_work;
      if target /= null then
        parent := target.get_parent_retained;
        if parent = null then
          second_window.add_child (target);
        else
          Guiyom.Widget.release_live (parent);
        end if;
        target := null;
      end if;
      if tab_widget /= null then
        parent := tab_widget.get_parent_retained;
        if parent = null then
          Guiyom.Widget.destroy (tab_widget);
        else
          Guiyom.Widget.release_live (parent);
        end if;
        tabs := null;
      end if;
      if not second_window.is_null then
        Guiyom.Widget.Window.destroy (second_window);
      end if;
      if not first_window.is_null then
        Guiyom.Widget.Window.destroy (first_window);
      end if;
      if initialized then
        -- Focus retirement can admit its last work while destroying a Window.
        drain_admitted_work;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      Guiyom.Text_Document.close (document);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized  := True;
    first_window := Guiyom.Widget.Window.create
      (session'unchecked_access, (width => 200, height => 160),
       "Detach source");
    second_window := Guiyom.Widget.Window.create
      (session'unchecked_access, (width => 200, height => 160),
       "Focus destination");
    if handoff = Page_Detach then
      tabs := Guiyom.Widget.Tab_View.create;
      first_window.add_child (Guiyom.Widget.Widget_Access(tabs));
    end if;
    if editor_kind then
      Guiyom.Text_Document.Tester.open_synthetic
        (document, 4096, "a", False, document_status);
      if document_status /= Guiyom.Text_Document.Success then
        raise Program_Error;
      end if;
      target := Guiyom.Widget.Widget_Access(
        Guiyom.Widget.Text_Editor.create (document));
    else
      target := Guiyom.Widget.Widget_Access(
        Guiyom.Widget.Text_Field.create ("abc"));
    end if;
    if handoff = Page_Detach then
      tabs.add_page ("Editor", target);
    else
      first_window.add_child (target);
    end if;
    if hold_editor_work then
      target.arrange ((x => 0, y => 0, width => 200, height => 160));
      references_before_focus :=
        Guiyom.Widget.Tester.active_reference_count_for_test (target.all);
      Guiyom.Widget.Text_Editor.Tester.pause_next_viewport_staging_for_test
        (Guiyom.Widget.Text_Editor.Object(target.all));
    end if;
    first_window.request_widget_focus (target);
    if hold_editor_work then
      paused :=
        Guiyom.Widget.Text_Editor.Tester.wait_for_viewport_staging_pause_for_test
          (Guiyom.Widget.Text_Editor.Object(target.all), timeout_secs => 5.0);
      if not paused or else
         Guiyom.Session.Tester.blocking_work_is_idle_for_test (session) or else
         Guiyom.Session.Tester.blocking_work_outstanding_for_test (session) = 0
         or else Guiyom.Widget.Tester.active_reference_count_for_test
           (target.all) <= references_before_focus
      then
        raise Program_Error with
          "Focus cleanup probe did not hold the real Editor staging worker";
      end if;
      Ada.Text_IO.Put_Line
        ("Focus cleanup probe: real staging worker paused with retained " &
         "Editor and outstanding Session work");
    end if;
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (first_window, Guiyom.Events.Focus_In, focus_in'access);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (second_window, Guiyom.Events.Focus_In, focus_in'access);
    Clair.Test.Assertions.assert_true
      (reporter, provider_active,
       "The cross-Window fixture must begin with an active editor provider " &
       "projection.");
    state.window := second_window;
    state.target := target;
    case handoff is
      when Page_Detach =>
        tabs.add_listener
          (Guiyom.Events.Focus_In, move_editor_on_focus'access, state'address);
        declare
          detached : constant Guiyom.Widget.Widget_Access
                   := tabs.detach_page (1);
        begin
          Clair.Test.Assertions.assert_true
            (reporter, detached = target,
             "The focused page must be the exact detached Widget.");
        end;
      when Native_Deactivation =>
        target.add_listener
          (Guiyom.Events.Focus_Out, move_editor_on_focus'access, state'address);
        Guiyom.Widget.Window.Tester.dispatch_event_for_test
          (first_window, Guiyom.Events.Focus_Out, focus_out'access);
      when Window_Destruction =>
        target.add_listener
          (Guiyom.Events.Focus_Out, move_editor_on_focus'access, state'address);
        Guiyom.Widget.Window.destroy (first_window);
    end case;
    Clair.Test.Assertions.assert_true
      (reporter,
       state.called = 1 and then target.is_focused and then
       provider_active and then
       Guiyom.Widget.Window.Presentation.focus_is_within
         (second_window, target),
       "Focus delivery may move the editor to another Window only after old " &
       "provider retirement, preserving the new activation.");
    if handoff = Native_Deactivation then
      Clair.Test.Assertions.assert_true
        (reporter, state.timestamp = 123456 and then state.sequence_id = 789,
         "Prepared native focus delivery must preserve the original " &
         "timestamp and sequence metadata.");
    end if;
    cleanup;
    if hold_editor_work and then
       (not drain_observed or else initialized or else
        Guiyom.Text_Document.is_open (document))
    then
      raise Program_Error with
        "Focus cleanup probe did not complete the owner-preserving drain";
    end if;
  exception
    when failure : others =>
      if hold_editor_work then
        -- Exit inside the owner scope: a failed regression must not unwind
        -- Session, Document, or callback storage still borrowed by the worker.
        begin
          Ada.Text_IO.Put_Line
            ("Focus cleanup probe: " &
             Ada.Exceptions.Exception_Information (failure));
        exception
          when others => null;
        end;
        GNAT.OS_Lib.OS_Exit (1);
      end if;
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin
          cleanup;
        exception
          when cleanup_failure : others =>
            begin
              Ada.Text_IO.Put_Line
                ("Cross-Window focus cleanup: " &
                 Ada.Exceptions.Exception_Information (cleanup_failure));
              if initialized then
                Ada.Text_IO.Put_Line
                  ("Cross-Window focus primary: " &
                   Ada.Exceptions.Exception_Information (primary));
              end if;
            exception
              when others => null;
            end;
            if initialized then
              -- Failed cleanup still owns Session tasks and borrowed stack
              -- state. Stop inside that owner scope rather than contaminate
              -- later scenarios or unwind storage whose release is unproved.
              GNAT.OS_Lib.OS_Exit (1);
            end if;
        end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end check_cross_window_fallback;

  procedure check_editor_cleanup_probe
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_cross_window_fallback
      (reporter, True, Window_Destruction, hold_editor_work => True);
  end check_editor_cleanup_probe;

  procedure run_editor_cleanup_probe_suite
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Held Editor cleanup", check_editor_cleanup_probe'access);
  end run_editor_cleanup_probe_suite;

  procedure run_editor_cleanup_probe is
    -- This is a process-liveness guard, never an ordering oracle.
    task Watchdog;
    task body Watchdog is
    begin
      delay 30.0;
      GNAT.OS_Lib.OS_Exit (2);
    end Watchdog;
    reporter : Clair.Test.Reporter.Context;
  begin
    Clair.Test.Reporter.set_suite_count (reporter, 1);
    Clair.Test.Reporter.run_suite
      (reporter, "Focus cleanup owner probe",
       run_editor_cleanup_probe_suite'access);
    GNAT.OS_Lib.OS_Exit
      (if Clair.Test.Reporter.has_failures (reporter) then 1 else 0);
  end run_editor_cleanup_probe;

  procedure test_editor_cleanup_retains_worker_owners
    (reporter : in out Clair.Test.Reporter.Context)
  is
    arguments : GNAT.OS_Lib.Argument_List (1 .. 1) :=
      [new String'("--focus-editor-cleanup-probe")];
    code : Integer;
  begin
    code := GNAT.OS_Lib.Spawn (Ada.Command_Line.Command_Name, arguments);
    GNAT.OS_Lib.Free (arguments(1));
    Clair.Test.Assertions.assert_true
      (reporter, code = 0,
       "Focus handoff cleanup must drain admitted Editor work before " &
       "releasing its fixture owners.");
  exception
    when others =>
      GNAT.OS_Lib.Free (arguments(1));
      raise;
  end test_editor_cleanup_retains_worker_owners;

  procedure test_field_cross_window_fallback
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_cross_window_fallback (reporter, False);
  end test_field_cross_window_fallback;
  procedure test_editor_cross_window_fallback
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_cross_window_fallback (reporter, True);
  end test_editor_cross_window_fallback;

  procedure check_reparent_cleanup_destroys_operand
    (reporter            : in out Clair.Test.Reporter.Context;
     destroy_destination : Boolean)
  is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    target : aliased Guiyom.Widget.Widget_Access := null;
    destination : aliased Guiyom.Widget.Widget_Access := null;
    target_finalized : aliased Natural := 0;
    target_reclaimed : aliased Natural := 0;
    destination_finalized : aliased Natural := 0;
    destination_reclaimed : aliased Natural := 0;
    activated : aliased Natural := 0;
    deactivated : aliased Natural := 0;
    rejected : Boolean := False;
    focus_in : aliased constant Guiyom.Events.Event
             := (kind => Guiyom.Events.Focus_In, others => <>);
    procedure cleanup is
    begin
      if target /= null then
        Guiyom.Widget.destroy (target);
      end if;
      if destination /= null then
        Guiyom.Widget.destroy (destination);
      end if;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if initialized then
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window      := Guiyom.Widget.Window.create
      (session'unchecked_access, (width => 100, height => 80),
       "Reparent retirement");
    destination := Guiyom.Widget.Tester.create_reclaim_probe
      (destination_finalized'unchecked_access,
       destination_reclaimed'unchecked_access);
    target := Guiyom.Widget.Tester.create_focus_projection_probe
      (target_finalized'unchecked_access, target_reclaimed'unchecked_access,
       activated'unchecked_access, deactivated'unchecked_access,
       destroy_on_focus_out =>
         (if destroy_destination then destination'unchecked_access
          else target'unchecked_access));
    window.add_child (target);
    window.request_widget_focus (target);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Focus_In, focus_in'access);
    begin
      destination.add_child (target);
    exception
      when Program_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then activated = 1 and then deactivated = 1 and then
       (if destroy_destination then destination = null else target = null),
       "Outer reparent admission must revalidate operands destroyed by old " &
       "provider completion.");
    cleanup;
    Clair.Test.Assertions.assert_true
      (reporter,
       target_finalized = 1 and then target_reclaimed = 1 and then
       destination_finalized = 1 and then destination_reclaimed = 1,
       "Reparent completion must retain then reclaim both exact operands " &
       "once, even when a callback destroys one.");
  exception
    when others =>
      cleanup;
      raise;
  end check_reparent_cleanup_destroys_operand;

  procedure test_reparent_cleanup_destroys_child
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_reparent_cleanup_destroys_operand (reporter, False);
  end test_reparent_cleanup_destroys_child;
  procedure test_reparent_cleanup_destroys_destination
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_reparent_cleanup_destroys_operand (reporter, True);
  end test_reparent_cleanup_destroys_destination;

  procedure test_field_native_handoff
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_cross_window_fallback (reporter, False, Native_Deactivation);
  end test_field_native_handoff;
  procedure test_editor_native_handoff
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_cross_window_fallback (reporter, True, Native_Deactivation);
  end test_editor_native_handoff;
  procedure test_field_teardown_handoff
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_cross_window_fallback (reporter, False, Window_Destruction);
  end test_field_teardown_handoff;
  procedure test_editor_teardown_handoff
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_cross_window_fallback (reporter, True, Window_Destruction);
  end test_editor_teardown_handoff;

  procedure test_teardown_rejects_composite_refocus
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    target : Guiyom.Widget.Widget_Access := null;
    replacement : Guiyom.Widget.Widget_Access := null;
    target_finalized : aliased Natural := 0;
    target_reclaimed : aliased Natural := 0;
    target_in : aliased Natural := 0;
    target_out : aliased Natural := 0;
    replacement_finalized : aliased Natural := 0;
    replacement_reclaimed : aliased Natural := 0;
    replacement_in : aliased Natural := 0;
    replacement_out : aliased Natural := 0;
    state : aliased Callback_State;
    focus_in : aliased constant Guiyom.Events.Event
             := (kind => Guiyom.Events.Focus_In, others => <>);
    procedure cleanup is
    begin
      if target /= null then
        Guiyom.Widget.destroy (target);
      end if;
      if replacement /= null then
        Guiyom.Widget.destroy (replacement);
      end if;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if initialized then
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window      := Guiyom.Widget.Window.create
      (session'unchecked_access, (width => 100, height => 80),
       "Teardown admission");
    target := Guiyom.Widget.Tester.create_focus_projection_probe
      (target_finalized'unchecked_access, target_reclaimed'unchecked_access,
       target_in'unchecked_access, target_out'unchecked_access);
    replacement := Guiyom.Widget.Tester.create_focus_projection_probe
      (replacement_finalized'unchecked_access,
       replacement_reclaimed'unchecked_access, replacement_in'unchecked_access,
       replacement_out'unchecked_access);
    window.add_child (target);
    window.add_child (replacement);
    window.request_widget_focus (target);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Focus_In, focus_in'access);
    state.root_request_target := replacement;
    target.add_listener
      (Guiyom.Events.Focus_Out, redirect_focus'access, state'address);
    target      := null;
    replacement := null;
    Guiyom.Widget.Window.destroy (window);
    cleanup;
    Clair.Test.Assertions.assert_true
      (reporter,
       state.called = 1 and then not state.root_request_admitted and then
       target_in = 1 and then target_out = 1 and then
       replacement_in = 0 and then target_finalized = 1 and then
       target_reclaimed = 1 and then replacement_finalized = 1 and then
       replacement_reclaimed = 1,
       "Teardown must close internal composite focus admission before " &
       "callbacks while completing old provider retirement and reclamation.");
  exception
    when others =>
      cleanup;
      raise;
  end test_teardown_rejects_composite_refocus;

  protected type Provider_Probe is
    procedure configure
      (pause_start : Boolean;
       fail_start  : Natural := 0;
       fail_stop   : Natural := 0);
    procedure arrive
      (focused : Boolean;
       paused  : out Boolean;
       failed  : out Boolean);
    entry wait_started;
    entry wait_released;
    procedure resume;
    function starts return Natural;
    function stops return Natural;
  private
    paused_start : Boolean := False;
    released : Boolean := True;
    started : Boolean := False;
    failing_starts : Natural := 0;
    failing_stops : Natural := 0;
    start_count : Natural := 0;
    stop_count : Natural := 0;
  end Provider_Probe;

  protected body Provider_Probe is
    procedure configure
      (pause_start : Boolean;
       fail_start  : Natural := 0;
       fail_stop   : Natural := 0) is
    begin
      paused_start   := pause_start;
      released       := not pause_start;
      started        := False;
      failing_starts := fail_start;
      failing_stops  := fail_stop;
    end configure;
    procedure arrive
      (focused : Boolean;
       paused  : out Boolean;
       failed  : out Boolean) is
    begin
      paused := focused and then paused_start;
      failed := False;
      if focused then
        start_count := start_count + 1;
        started     := True;
        if failing_starts > 0 then
          failing_starts := failing_starts - 1;
          failed         := True;
        end if;
      else
        stop_count := stop_count + 1;
        if failing_stops > 0 then
          failing_stops := failing_stops - 1;
          failed        := True;
        end if;
      end if;
    end arrive;
    entry wait_started when started is
    begin
      null;
    end wait_started;
    entry wait_released when released is
    begin
      null;
    end wait_released;
    procedure resume is
    begin
      released := True;
    end resume;
    function starts return Natural is (start_count);
    function stops return Natural is (stop_count);
  end Provider_Probe;

  package Provider_Probe_Conversions is new
    System.Address_To_Access_Conversions (Provider_Probe);

  procedure observe_provider_focus
    (focused   : Boolean;
     user_data : System.Address)
  is
    probe : constant Provider_Probe_Conversions.Object_Pointer
          := Provider_Probe_Conversions.to_pointer (user_data);
    paused : Boolean;
    failed : Boolean;
  begin
    probe.arrive (focused, paused, failed);
    if paused then
      probe.wait_released;
    end if;
    if failed then
      raise Program_Error with
        (if focused then "provider start fixture"
         else "provider stop fixture");
    end if;
  end observe_provider_focus;

  type Provider_Move_State is record
    window : Guiyom.Widget.Window.Handle;
    target : Guiyom.Widget.Widget_Access;
    probe : access Provider_Probe;
    moved : Boolean := False;
    admitted : Boolean := False;
  end record;
  package Provider_Move_Conversions is new
    System.Address_To_Access_Conversions (Provider_Move_State);

  procedure move_during_provider_focus
    (focused   : Boolean;
     user_data : System.Address)
  is
    state : constant Provider_Move_Conversions.Object_Pointer
          := Provider_Move_Conversions.to_pointer (user_data);
  begin
    observe_provider_focus (focused, state.probe.all'address);
    if focused and then not state.moved then
      state.moved := True;
      state.window.add_child (state.target);
      state.window.request_widget_focus (state.target);
      state.admitted := state.target.is_focused;
    end if;
  end move_during_provider_focus;

  procedure check_provider_starting
    (reporter        : in out Clair.Test.Reporter.Context;
     editor_kind     : Boolean;
     failure_case    : Boolean := False;
     fail_retirement : Boolean := False;
     move_case       : Boolean := False)
  is
    use type Guiyom.Text_Input.Activation_Epoch;
    use type Guiyom.Text_Document.Status;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    second_window : Guiyom.Widget.Window.Handle
                  := Guiyom.Widget.Window.NULL_HANDLE;
    move_state : aliased Provider_Move_State;
    document : Guiyom.Text_Document.Context;
    document_status : Guiyom.Text_Document.Status;
    target : Guiyom.Widget.Widget_Access := null;
    probe : aliased Provider_Probe;
    paused : Boolean := False;
    failed : Boolean := False;
    first_epoch : Guiyom.Text_Input.Activation_Epoch;
    next_epoch : Guiyom.Text_Input.Activation_Epoch;
    revision : Guiyom.Text_Input.Revision;
    snapshot : Guiyom.Text_Input.Snapshot;
    status : Guiyom.Text_Input.Status;

    function activation return Guiyom.Text_Input.Activation_Epoch is
    begin
      if editor_kind then
        Guiyom.Widget.Text_Editor.Tester.input_authority_for_test
          (Guiyom.Widget.Text_Editor.Object(target.all), revision, next_epoch);
        return next_epoch;
      end if;
      Guiyom.Widget.Text_Field.Tester.capture_native_text_snapshot_for_test
        (Guiyom.Widget.Text_Field.Object(target.all), snapshot, status,
         require_focus => False);
      return snapshot.activation_epoch;
    end activation;

    procedure wait_input_idle is
    begin
      for attempt in 1 .. 5_000 loop
        pragma Unreferenced (attempt);
        exit when Guiyom.Session.Tester.blocking_work_is_idle_for_test
          (session);
        delay 0.001;
      end loop;
      if not Guiyom.Session.Tester.blocking_work_is_idle_for_test (session)
      then
        raise Program_Error with "Provider fixture input work did not settle";
      end if;
    end wait_input_idle;

    procedure cleanup is
    begin
      probe.resume;
      if initialized then
        wait_input_idle;
      end if;
      if not second_window.is_null then
        Guiyom.Widget.Window.destroy (second_window);
        target := null;
      end if;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
        target := null;
      elsif target /= null then
        Guiyom.Widget.destroy (target);
      end if;
      if initialized then
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
      Guiyom.Text_Document.close (document);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (session'unchecked_access, (width => 100, height => 80),
       "Provider starting ownership");
    if editor_kind then
      Guiyom.Text_Document.Tester.open_synthetic
        (document, 3, "abc", False, document_status);
      if document_status /= Guiyom.Text_Document.Success then
        raise Program_Error;
      end if;
      target := Guiyom.Widget.Widget_Access(
        Guiyom.Widget.Text_Editor.create (document));
      Guiyom.Widget.Text_Editor.Tester.set_cim_focus_probe_for_test
        (Guiyom.Widget.Text_Editor.Object(target.all),
         observe_provider_focus'access, probe'address);
    else
      target := Guiyom.Widget.Widget_Access(
        Guiyom.Widget.Text_Field.create ("abc"));
      Guiyom.Widget.Text_Field.Tester.set_cim_focus_probe_for_test
        (Guiyom.Widget.Text_Field.Object(target.all),
         observe_provider_focus'access, probe'address);
    end if;
    window.add_child (target);
    if move_case then
      second_window := Guiyom.Widget.Window.create
        (session'unchecked_access, (width => 100, height => 80),
         "Provider destination");
      move_state :=
        (window => second_window, target => target,
         probe => probe'unchecked_access, others => <>);
      if editor_kind then
        Guiyom.Widget.Text_Editor.Tester.set_cim_focus_probe_for_test
          (Guiyom.Widget.Text_Editor.Object(target.all),
           move_during_provider_focus'access, move_state'address);
      else
        Guiyom.Widget.Text_Field.Tester.set_cim_focus_probe_for_test
          (Guiyom.Widget.Text_Field.Object(target.all),
           move_during_provider_focus'access, move_state'address);
      end if;
      window.request_widget_focus (target);
      wait_input_idle;
      Clair.Test.Assertions.assert_true
        (reporter,
         move_state.moved and then not move_state.admitted and then
         not target.is_focused and then probe.starts = 1 and then
         probe.stops = 1 and then
         activation = Guiyom.Text_Input.NO_ACTIVATION,
         "Reentrant cross-Window focus must reject the starting epoch " &
         "and retire only the original provider projection.");
      second_window.request_widget_focus (target);
      wait_input_idle;
      first_epoch := activation;
      window.request_widget_focus (null);
      Clair.Test.Assertions.assert_true
        (reporter,
         target.is_focused and then activation = first_epoch and then
         first_epoch /= Guiyom.Text_Input.NO_ACTIVATION and then
         probe.starts = 2 and then probe.stops = 1,
         "Old Window reconciliation must preserve the new Window's " &
         "provider projection after the starter has retired.");
      cleanup;
      return;
    end if;
    if failure_case then
      probe.configure
        (pause_start => False, fail_start => 1,
         fail_stop => (if fail_retirement then 1 else 0));
      declare
        original_failure : Boolean := False;
      begin
        begin
          window.request_widget_focus (target);
        exception
          when failure : Program_Error =>
            original_failure := Ada.Exceptions.exception_message (failure)
              = "provider start fixture";
        end;
        wait_input_idle;
        Clair.Test.Assertions.assert_true
          (reporter,
           original_failure and then target.is_focused and then
           probe.starts = 1 and then probe.stops = 1 and then
           Guiyom.Widget.Tester.active_reference_count_for_test (target.all)
             = (if fail_retirement then 2 else 1),
           "Failed initial activation must preserve the first failure and " &
           "retain exactly the provider cleanup obligation that remains.");
      end;
      first_epoch := activation;
      Guiyom.Widget.Tester.reconcile_text_focus_for_test (target.all);
      wait_input_idle;
      Clair.Test.Assertions.assert_true
        (reporter,
         target.is_focused and then activation = first_epoch and then
         probe.starts = 2 and then
         probe.stops = (if fail_retirement then 2 else 1) and then
         Guiyom.Widget.Tester.active_reference_count_for_test (target.all) = 2,
         "Retry with an unchanged desired target must retire the failed " &
         "start before creating one replacement provider projection.");
      window.request_widget_focus (null);
      wait_input_idle;
      Clair.Test.Assertions.assert_true
        (reporter,
         activation = Guiyom.Text_Input.NO_ACTIVATION and then
         probe.stops = (if fail_retirement then 3 else 2) and then
         Guiyom.Widget.Tester.active_reference_count_for_test (target.all) = 0,
         "Recovered provider ownership and logical focus must drain once.");
      cleanup;
      return;
    end if;
    probe.configure (pause_start => True);
    declare
      joined : Boolean := False;
      task starter is
        entry start;
        entry completed (failed : out Boolean);
      end starter;
      task body starter is
        error : Boolean := False;
      begin
        select
          accept start;
        or
          terminate;
        end select;
        begin
          window.request_widget_focus (target);
        exception
          when others => error := True;
        end;
        accept completed (failed : out Boolean) do
          failed := error;
        end completed;
      end starter;
    begin
      starter.start;
      select
        probe.wait_started;
        paused := True;
      or
        delay 3.0;
      end select;
      Clair.Test.Assertions.assert_true
        (reporter, paused,
         "The provider fixture must pause initial Focus_In off LCBS.");
      first_epoch := activation;
      target.on_focus_out (null);
      target.on_focus_in (null);
      Clair.Test.Assertions.assert_true
        (reporter,
         not target.is_focused and then activation = first_epoch and then
         first_epoch /= Guiyom.Text_Input.NO_ACTIVATION,
         "Logical refocus must not replace an in-flight provider epoch.");
      probe.resume;
      starter.completed (failed);
      joined := True;
    exception
      when others =>
        probe.resume;
        if not joined then
          starter.completed (failed);
        end if;
        raise;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       not failed and then probe.starts = 1 and then probe.stops = 1 and then
       activation = Guiyom.Text_Input.NO_ACTIVATION,
       "The starter must retire its exact provider once after logical loss.");
    window.request_widget_focus (null);
    window.request_widget_focus (target);
    Clair.Test.Assertions.assert_true
      (reporter,
       target.is_focused and then activation /= first_epoch and then
       activation /= Guiyom.Text_Input.NO_ACTIVATION and then probe.starts = 2,
       "Completed starting retirement must permit a fresh provider epoch.");
    cleanup;
  exception
    when failure : others =>
      declare
        first_error : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.save_occurrence (first_error, failure);
        begin
          cleanup;
        exception
          when others => null;
        end;
        Ada.Exceptions.reraise_occurrence (first_error);
      end;
  end check_provider_starting;

  procedure test_field_provider_starting
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_provider_starting (reporter, False);
  end test_field_provider_starting;

  procedure test_editor_provider_starting
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_provider_starting (reporter, True);
  end test_editor_provider_starting;

  procedure test_field_start_failure
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_provider_starting
      (reporter, False,
       failure_case => True, fail_retirement => False);
  end test_field_start_failure;

  procedure test_field_start_cleanup_failure
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_provider_starting
      (reporter, False,
       failure_case => True, fail_retirement => True);
  end test_field_start_cleanup_failure;

  procedure test_editor_start_failure
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_provider_starting
      (reporter, True,
       failure_case => True, fail_retirement => False);
  end test_editor_start_failure;

  procedure test_editor_start_cleanup_failure
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_provider_starting
      (reporter, True,
       failure_case => True, fail_retirement => True);
  end test_editor_start_cleanup_failure;

  procedure check_provider_reservation
    (reporter    : in out Clair.Test.Reporter.Context;
     editor_kind : Boolean)
  is
    use type Guiyom.Text_Input.Activation_Epoch;
    use type Guiyom.Text_Document.Status;
    first_root : aliased Focus_Root;
    second_root : aliased Focus_Root;
    target : Guiyom.Widget.Widget_Access := null;
    document : Guiyom.Text_Document.Context;
    status : Guiyom.Text_Document.Status;
    probe : aliased Provider_Probe;
    first_epoch : Guiyom.Text_Input.Activation_Epoch;
    second_epoch : Guiyom.Text_Input.Activation_Epoch;
    remaining : Guiyom.Text_Input.Activation_Epoch;
    procedure cleanup is
    begin
      if target /= null then
        Guiyom.Widget.destroy (target);
      end if;
      Guiyom.Text_Document.close (document);
    end cleanup;
  begin
    if editor_kind then
      Guiyom.Text_Document.Tester.open_synthetic
        (document, 3, "abc", False, status);
      if status /= Guiyom.Text_Document.Success then
        raise Program_Error;
      end if;
      target := Guiyom.Widget.Widget_Access(
        Guiyom.Widget.Text_Editor.create (document));
      Guiyom.Widget.Text_Editor.Tester.set_cim_focus_probe_for_test
        (Guiyom.Widget.Text_Editor.Object(target.all),
         observe_provider_focus'access, probe'address);
    else
      target := Guiyom.Widget.Widget_Access(
        Guiyom.Widget.Text_Field.create ("abc"));
      Guiyom.Widget.Text_Field.Tester.set_cim_focus_probe_for_test
        (Guiyom.Widget.Text_Field.Object(target.all),
         observe_provider_focus'access, probe'address);
    end if;
    first_root.add_child (target);
    target.on_focus_in (null);
    remaining := Guiyom.Widget.Tester.reserve_text_focus_for_test
      (target, second_root'unchecked_access);
    first_epoch := Guiyom.Widget.Tester.reserve_text_focus_for_test
      (target, first_root'unchecked_access);
    Clair.Test.Assertions.assert_true
      (reporter,
       remaining = Guiyom.Text_Input.NO_ACTIVATION and then
       first_epoch /= Guiyom.Text_Input.NO_ACTIVATION and then
       probe.starts = 0 and then probe.stops = 0,
       "Only the captured exact boundary may reserve; reservation must " &
       "make no provider call.");
    target.on_focus_out (null);
    second_root.add_child (target);
    target.on_focus_in (null);
    remaining := Guiyom.Widget.Tester.activate_text_focus_for_test
      (target, first_root'unchecked_access, first_epoch);
    Clair.Test.Assertions.assert_true
      (reporter,
       not target.is_focused and then
       remaining = Guiyom.Text_Input.NO_ACTIVATION,
       "An unentered reservation must exclude cross-boundary activation.");
    remaining := Guiyom.Widget.Tester.invoke_text_focus_for_test
      (target, False, first_epoch);
    Clair.Test.Assertions.assert_true
      (reporter, remaining = Guiyom.Text_Input.NO_ACTIVATION,
       "Unentered provider retirement must consume its exact reservation.");
    target.on_focus_in (null);
    remaining := Guiyom.Widget.Tester.reserve_text_focus_for_test
      (target, first_root'unchecked_access);
    second_epoch := Guiyom.Widget.Tester.reserve_text_focus_for_test
      (target, second_root'unchecked_access);
    Clair.Test.Assertions.assert_true
      (reporter,
       remaining = Guiyom.Text_Input.NO_ACTIVATION and then
       second_epoch /= first_epoch and then
       probe.starts = 0 and then probe.stops = 0,
       "Reserved-only retirement must release admission without foreign " &
       "Focus_Out, and the former root must not reserve the new epoch.");
    remaining := Guiyom.Widget.Tester.activate_text_focus_for_test
      (target, second_root'unchecked_access, second_epoch);
    Clair.Test.Assertions.assert_true
      (reporter, remaining = second_epoch,
       "The admitted provider must publish the reserved epoch unchanged.");
    target.on_focus_out (null);
    remaining := Guiyom.Widget.Tester.invoke_text_focus_for_test
      (target, False, second_epoch);
    Clair.Test.Assertions.assert_true
      (reporter,
       remaining = Guiyom.Text_Input.NO_ACTIVATION and then
       probe.starts = 1 and then probe.stops = 1,
       "The new boundary must own exactly one provider activation/retirement.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end check_provider_reservation;

  procedure test_field_provider_reservation
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_provider_reservation (reporter, False);
  end test_field_provider_reservation;

  procedure test_field_provider_move
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_provider_starting (reporter, False, move_case => True);
  end test_field_provider_move;

  procedure test_editor_provider_reservation
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_provider_reservation (reporter, True);
  end test_editor_provider_reservation;

  procedure test_editor_provider_move
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_provider_starting (reporter, True, move_case => True);
  end test_editor_provider_move;

  procedure run_traversal_probe (mode : String)
  is
    -- A regression cannot hang the aggregate. This deadline is only a process
    -- watchdog; correctness does not depend on task ordering or elapsed time.
    task Watchdog;
    task body Watchdog is
    begin
      delay 5.0;
      GNAT.OS_Lib.OS_Exit (2);
    end Watchdog;
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle;
    target : Guiyom.Widget.Widget_Access;
    scope : Guiyom.Widget.Widget_Access;
    inside : Guiyom.Widget.Widget_Access;
    outside : Guiyom.Widget.Widget_Access;
    batch : Guiyom.Render_Commands.Batch;
    tab_key : aliased constant Guiyom.Events.Event
            := (kind => Guiyom.Events.Key_Press,
                key => (logical_key =>
                          (standard => Guiyom.Events.Standard_Tab,
                           others => <>),
                        modifiers =>
                          (standard_known => Guiyom.Events.STANDARD_MOD_SHIFT,
                           standard_active =>
                             (if mode = "previous"
                              then Guiyom.Events.STANDARD_MOD_SHIFT else 0),
                           others => <>), others => <>), others => <>);
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    window := Guiyom.Widget.Window.create
      (session'unchecked_access, (width => 200, height => 120),
       "Bounded focus traversal");
    target := Guiyom.Widget.Widget_Access(
      Guiyom.Widget.Button.create ("Hidden target"));
    window.set_visible (True);
    if mode in "outside-next" | "outside-previous" | "hidden-ancestor" then
      scope := new Focus_Root;
      inside := Guiyom.Widget.Widget_Access(
        Guiyom.Widget.Button.create ("Inside"));
      outside := Guiyom.Widget.Widget_Access(
        Guiyom.Widget.Button.create ("Outside"));
      if mode = "hidden-ancestor" then
        scope.add_child (target);
        target.add_child (inside);
        window.add_child (scope);
        window.add_child (outside);
        window.request_widget_focus (target);
        scope.set_visible (False);
        Guiyom.Widget.Window.Tester.dispatch_event_for_test
          (window, Guiyom.Events.Key_Press, tab_key'access);
        if not outside.is_focused or else inside.is_focused then
          raise Program_Error with "traversal entered a hidden ancestor";
        end if;
      else
        scope.add_child (inside);
        if mode = "outside-next" then
          window.add_child (target);
          window.add_child (outside);
          window.add_child (scope);
        else
          window.add_child (scope);
          window.add_child (outside);
          window.add_child (target);
        end if;
        window.request_widget_focus (target);
        Guiyom.Widget.Window.Presentation.advance_focus_within
          (window, scope,
           (if mode = "outside-next" then Guiyom.Widget.Focus.Next
            else Guiyom.Widget.Focus.Previous));
        if not inside.is_focused or else outside.is_focused then
          raise Program_Error with "traversal escaped its supplied scope";
        end if;
      end if;
      Guiyom.Widget.Window.destroy (window);
      Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      GNAT.OS_Lib.OS_Exit (0);
    end if;
    window.add_child (target);
    window.request_widget_focus (target);
    target.set_visible (False);
    if not Guiyom.Widget.Window.Presentation.focus_is_within (window, target)
    then
      raise Program_Error with "hidden target fixture lost semantic focus";
    end if;
    if mode = "hidden-root" then
      window.set_visible (False);
    elsif mode not in "next" | "previous" then
      raise Program_Error with "unknown focus traversal probe mode";
    end if;
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Key_Press, tab_key'access);
    target.draw (batch);
    if not Guiyom.Widget.Window.Presentation.focus_is_within (window, target)
      or else not batch.commands.is_empty
    then
      raise Program_Error with "excluded target changed or emitted paint";
    end if;
    Guiyom.Render_Commands.clear (batch);
    Guiyom.Widget.Window.destroy (window);
    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    GNAT.OS_Lib.OS_Exit (0);
  exception
    when failure : others =>
      Ada.Text_IO.Put_Line
        ("Focus traversal probe: " &
         Ada.Exceptions.Exception_Information (failure));
      GNAT.OS_Lib.OS_Exit (1);
  end run_traversal_probe;

  procedure test_traversal_is_bounded
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check (mode : String) is
      arguments : GNAT.OS_Lib.Argument_List (1 .. 2) :=
        [new String'("--focus-traversal-probe"), new String'(mode)];
      code : Integer;
    begin
      code := GNAT.OS_Lib.Spawn (Ada.Command_Line.Command_Name, arguments);
      for argument of arguments loop
        GNAT.OS_Lib.Free (argument);
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, code = 0,
         "Focus traversal must terminate for excluded target: " & mode);
    exception
      when others =>
        for argument of arguments loop
          GNAT.OS_Lib.Free (argument);
        end loop;
        raise;
    end check;
  begin
    check ("next");
    check ("previous");
    check ("hidden-root");
    check ("hidden-ancestor");
    check ("outside-next");
    check ("outside-previous");
  end test_traversal_is_bounded;

  procedure test_indicator_native_roundtrip
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle
           := Guiyom.Widget.Window.NULL_HANDLE;
    target : Guiyom.Widget.Widget_Access := null;
    counters : aliased Callback_State;
    focus_in : aliased constant Guiyom.Events.Event
             := (kind => Guiyom.Events.Focus_In, others => <>);
    focus_out : aliased constant Guiyom.Events.Event
              := (kind => Guiyom.Events.Focus_Out, others => <>);
    tab_key : aliased Guiyom.Events.Event
            := (kind => Guiyom.Events.Key_Press,
                key => (logical_key =>
                          (standard => Guiyom.Events.Standard_Tab,
                           others => <>), others => <>), others => <>);
    before : Natural;
    procedure native_out is
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Focus_Out, focus_out'access);
    end native_out;
    procedure native_in is
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Focus_In, focus_in'access);
    end native_in;
    procedure cleanup is
    begin
      if not window.is_null then
        target := null;
        Guiyom.Widget.Window.destroy (window);
      end if;
      if initialized then
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (session'unchecked_access, (width => 200, height => 120),
       "Indicator roundtrip");
    target := Guiyom.Widget.Widget_Access(
      Guiyom.Widget.Button.create ("Target"));
    window.add_child (target);
    window.set_visible (True);
    native_in;
    target.add_listener
      (Guiyom.Events.Focus_In, redirect_focus'access, counters'address);
    target.add_listener
      (Guiyom.Events.Focus_Out, redirect_focus'access, counters'address);

    for visible in Boolean loop
      window.request_widget_focus (target, show_indicator => visible);
      for cycle in 1 .. 8 loop
        native_out;
        Clair.Test.Assertions.assert_true
          (reporter, not target.is_focused and then
           not target.is_focus_visible and then
           Guiyom.Widget.Window.Presentation.focus_is_within (window, target),
           "Native deactivation hides the mirror but remembers its target.");
        native_in;
        Clair.Test.Assertions.assert_true
          (reporter, target.is_focused and then
           target.is_focus_visible = visible,
           "Native reactivation must restore the target's indicator intent.");
      end loop;
    end loop;

    native_out;
    before := counters.called;
    window.request_widget_focus (target, show_indicator => False);
    window.request_widget_focus (target, show_indicator => True);
    Clair.Test.Assertions.assert_true
      (reporter, not target.is_focused and then
       not target.is_focus_visible and then counters.called = before,
       "Inactive same-target intent changes must not paint or notify focus.");
    native_in;
    Clair.Test.Assertions.assert_true
      (reporter, target.is_focus_visible,
       "Reactivation must apply the last admitted indicator intent.");

    window.request_widget_focus (target, show_indicator => False);
    before := counters.called;
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Key_Press, tab_key'access);
    Clair.Test.Assertions.assert_true
      (reporter, target.is_focused and then target.is_focus_visible and then
       counters.called = before,
       "Tab wrapping to the only eligible target must reveal without handoff.");

    window.request_widget_focus (target, show_indicator => False);
    before := counters.called;
    tab_key.key.modifiers :=
      (standard_known => Guiyom.Events.STANDARD_MOD_SHIFT,
       standard_active => Guiyom.Events.STANDARD_MOD_SHIFT, others => <>);
    Guiyom.Widget.Window.Tester.dispatch_event_for_test
      (window, Guiyom.Events.Key_Press, tab_key'access);
    Clair.Test.Assertions.assert_true
      (reporter, target.is_focused and then target.is_focus_visible and then
       counters.called = before,
       "Shift+Tab wrapping to the sole target must reveal without handoff.");

    window.request_widget_focus (null);
    native_out;
    native_in;
    Clair.Test.Assertions.assert_true
      (reporter, not target.is_focused and then not target.is_focus_visible,
       "A cleared target must not regain its remembered indicator.");
    cleanup;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin
          cleanup;
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end test_indicator_native_roundtrip;

  procedure test_inactive_focus_eligibility
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle
           := Guiyom.Widget.Window.NULL_HANDLE;
    target : Guiyom.Widget.Widget_Access := null;
    other : Guiyom.Widget.Widget_Access := null;
    focus_in : aliased constant Guiyom.Events.Event
             := (kind => Guiyom.Events.Focus_In, others => <>);
    focus_out : aliased constant Guiyom.Events.Event
              := (kind => Guiyom.Events.Focus_Out, others => <>);
    procedure native (active : Boolean) is
    begin
      if active then
        Guiyom.Widget.Window.Tester.dispatch_event_for_test
          (window, Guiyom.Events.Focus_In, focus_in'access);
      else
        Guiyom.Widget.Window.Tester.dispatch_event_for_test
          (window, Guiyom.Events.Focus_Out, focus_out'access);
      end if;
    end native;
    procedure cleanup is
    begin
      if not window.is_null then
        target := null;
        other := null;
        Guiyom.Widget.Window.destroy (window);
      end if;
      if initialized then
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (session'unchecked_access, (width => 200, height => 120),
       "Inactive focus eligibility");
    target := Guiyom.Widget.Widget_Access(
      Guiyom.Widget.Button.create ("Target"));
    other := Guiyom.Widget.Widget_Access(
      Guiyom.Widget.Button.create ("Other"));
    window.add_child (target);
    window.add_child (other);
    native (True);
    window.request_widget_focus (target);
    native (False);
    target.set_focusable (False);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Presentation.focus_is_within (window, target),
       "Demotion must retire the remembered target while inactive.");
    native (True);
    Clair.Test.Assertions.assert_true
      (reporter, not target.is_focused and then not target.is_focus_visible,
       "Reactivation must not revive a demoted focus target.");

    target.set_focusable (True);
    window.request_widget_focus (target);
    native (False);
    target.set_enabled (False);
    target.set_enabled (True);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Presentation.focus_is_within (window, target),
       "Disable/re-enable must not preserve stale remembered focus.");
    native (True);
    Clair.Test.Assertions.assert_true
      (reporter, not target.is_focused,
       "Re-enabling a retired target must not reacquire focus implicitly.");

    window.request_widget_focus (other);
    native (False);
    target.set_enabled (False);
    target.set_focusable (False);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Presentation.focus_is_within (window, other),
       "Changing an unrelated target must preserve remembered focus.");
    window.request_widget_focus (target, show_indicator => False);
    native (True);
    Clair.Test.Assertions.assert_true
      (reporter, other.is_focused and then other.is_focus_visible,
       "The unrelated remembered target retains its keyboard indication.");
    target.set_enabled (True);
    target.set_focusable (True);
    window.remove_child (other);
    target.add_child (other);
    window.request_widget_focus (other);
    native (False);
    target.set_enabled (False);
    target.set_focusable (False);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Presentation.focus_is_within (window, other),
       "Local parent eligibility must not retire its focused child.");
    native (True);
    Clair.Test.Assertions.assert_true
      (reporter, other.is_focused and then other.is_focus_visible,
       "A child retains its own enabled/focusable contract " &
       "after parent change.");

    cleanup;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin
          cleanup;
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end test_inactive_focus_eligibility;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Focus traversal stays bounded outside visible scope",
       test_traversal_is_bounded'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Inactive focus eligibility retires exact target",
       test_inactive_focus_eligibility'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Focus indicator intent survives native activation",
       test_indicator_native_roundtrip'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Field provider reservation ownership",
       test_field_provider_reservation'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Field provider move ownership",
       test_field_provider_move'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Editor provider reservation ownership",
       test_editor_provider_reservation'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Editor provider move ownership",
       test_editor_provider_move'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Field provider start failure",
       test_field_start_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Field provider start cleanup failure",
       test_field_start_cleanup_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Editor provider start failure",
       test_editor_start_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Editor provider start cleanup failure",
       test_editor_start_cleanup_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Field provider starting owns its exact epoch",
       test_field_provider_starting'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Editor provider starting owns its exact epoch",
       test_editor_provider_starting'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Native Field focus-out transfers provider focus",
       test_field_native_handoff'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Native Editor focus-out transfers provider focus",
       test_editor_native_handoff'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Window teardown transfers Field provider focus",
       test_field_teardown_handoff'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Window teardown transfers Editor provider focus",
       test_editor_teardown_handoff'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Focus cleanup retains admitted Editor worker owners",
       test_editor_cleanup_retains_worker_owners'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Window teardown closes composite focus admission",
       test_teardown_rejects_composite_refocus'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Field fallback callback transfers provider focus",
       test_field_cross_window_fallback'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Editor fallback callback transfers provider focus",
       test_editor_cross_window_fallback'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Reparent completion survives child destruction",
       test_reparent_cleanup_destroys_child'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Reparent completion survives destination destruction",
       test_reparent_cleanup_destroys_destination'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Field closing activation rejects revival",
       test_field_closing_activation'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Editor closing activation rejects revival",
       test_editor_closing_activation'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Public Window focus rejects an enclosing lease",
       test_public_window_focus_rejects_outer_lease'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Old provider cleanup preserves a new activation",
       test_old_projection_retry_preserves_new_activation'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Parent storage pin bridges retirement race",
       test_parent_pin_retirement_race'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Show delivers newly prepared focus receipt",
       test_show_prepared_receipt'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Hide/show cannot revive focus receipt",
       test_hide_show_stale_receipt'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Disable/enable cannot revive focus receipt",
       test_disable_enable_stale_receipt'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Focus callback leaves root boundary available",
       test_root_notification_releases_boundary'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Focused child reparenting retires old owner",
       test_focused_child_detach_retires_owner'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Destroyed current focus settles its hold",
       test_destroyed_current_releases_hold'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Local focus revision exhaustion retires",
       test_local_revision_exhaustion'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Foreign focus destination rejects before lock",
       test_foreign_destination'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Foreign same-target refresh rejects before lock",
       test_foreign_same_target'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Focus activation preflight preserves old authority",
       test_activation_preflight_preserves_focus'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Focus_Out restores old target", test_restore_old'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Focus_Out redirects destination", test_redirect_third'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Focus_In redirects remaining listeners",
       test_redirect_from_in'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Focus callback destroys superseded destination",
       test_destroy_destination'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Rejected retired focus destination preserves authority",
       test_rejected_destination_preserves_focus'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Empty Focus observations reject ABA and distinguish failed retain",
       test_empty_focus_observation'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Focus generation exhaustion retires without revival",
       test_generation_exhaustion'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Focus notification failure settles committed destination",
       test_failure_keeps_committed_focus'access);
  end run;
end Tests.Focus_Transitions;

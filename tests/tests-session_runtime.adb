-- ============================================================================
-- tests-session_runtime.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Display.Reference_Provider;
with Guiyom.Display_Provider;
with Guiyom.Events;
with Guiyom.Rendering_Profile.Skia;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Runtime;
with Guiyom.Session;
with Guiyom.Session.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;

package body Tests.Session_Runtime is

  use type Guiyom.Display_Provider.Provider_Access;
  use type Guiyom.Events.Event_Type;
  use type Guiyom.Runtime.State;

  procedure assert_status
    (reporter : in out Clair.Test.Reporter.Context;
     actual   : Clair.Status.Code;
     expected : Clair.Status.Code;
     message  : String) is
  begin
    Clair.Test.Assertions.assert_equal_integer
      (reporter,
       Integer(actual),
       Integer(expected),
       message);
  end assert_status;

  procedure assert_closed_session_finalize_rejected
    (reporter : in out Clair.Test.Reporter.Context;
     session  : in out Guiyom.Session.Context;
     message  : String)
  is
    rejected : Boolean := False;
  begin
    begin
      Guiyom.Session.finalize (session);
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       rejected,
       True,
       message);
  end assert_closed_session_finalize_rejected;

  procedure cleanup
    (session : in out Guiyom.Session.Context;
     runtime : aliased in out Guiyom.Runtime.Context;
     profile : in out Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
     owner   : in out Guiyom.Display.Reference_Provider.Provider_Owner) is
  begin
    begin
      Guiyom.Session.finalize (session);
    exception
      when others =>
        null;
    end;

    if Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Ready then
      declare
        ignored : constant Clair.Status.Code :=
          Guiyom.Runtime.shutdown (runtime);
        pragma unreferenced (ignored);
      begin
        null;
      end;
    end if;

    if Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Closing and then
       Guiyom.Runtime.get_active_session_count (runtime) = 0
    then
      declare
        ignored : constant Clair.Status.Code :=
          Guiyom.Runtime.finalize (runtime);
        pragma unreferenced (ignored);
      begin
        null;
      end;
    end if;

    declare
      ignored : constant Clair.Status.Code :=
        Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize (profile);
      pragma unreferenced (ignored);
    begin
      null;
    end;

    if Guiyom.Display.Reference_Provider.get_provider (owner) /= null then
      declare
        ignored : constant Clair.Status.Code :=
          Guiyom.Display.Reference_Provider.destroy_provider (owner);
        pragma unreferenced (ignored);
      begin
        null;
      end;
    end if;
  exception
    when others =>
      null;
  end cleanup;

  procedure test_session_holds_runtime_lease
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime : aliased Guiyom.Runtime.Context;
    session : Guiyom.Session.Context;
    owner   : Guiyom.Display.Reference_Provider.Provider_Owner;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    status  : Clair.Status.Code;
  begin
    status := Guiyom.Display.Reference_Provider.create_provider (owner);
    assert_status
      (reporter, status, Clair.Status.OK,
       "The Session test must create an explicit reference Display Provider " &
       "Owner.");

    status := Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize
      (profile_fixture);
    assert_status
      (reporter, status, Clair.Status.OK,
       "The test must create an owner-local Skia Rendering Profile.");

    status := Guiyom.Runtime.initialize
      (runtime,
       Guiyom.Display.Reference_Provider.get_provider (owner),
       Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile (profile_fixture));
    assert_status
      (reporter,
       status,
       Clair.Status.OK,
       "The host Runtime must initialize before its Session.");

    Guiyom.Session.initialize (session, runtime);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Runtime.get_active_session_count (runtime),
       1,
       "A Runtime-backed Session must hold exactly one active lease.");

    status := Guiyom.Runtime.shutdown (runtime);
    assert_status
      (reporter,
       status,
       Clair.Status.OK,
       "Runtime shutdown must enter Closing while a Session is active.");

    status := Guiyom.Runtime.finalize (runtime);
    assert_status
      (reporter,
       status,
       Clair.Status.INVALID_STATE,
       "Runtime finalization must reject an active Session lease.");

    Guiyom.Session.finalize (session);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Runtime.get_active_session_count (runtime),
       0,
       "Session finalization must release its Runtime lease exactly once.");

    assert_closed_session_finalize_rejected
      (reporter,
       session,
       "Repeated Session finalization must be rejected.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Runtime.get_active_session_count (runtime),
       0,
       "Rejected repeated finalization must not release a duplicate lease.");

    status := Guiyom.Runtime.finalize (runtime);
    assert_status
      (reporter,
       status,
       Clair.Status.OK,
       "Runtime finalization must succeed after Session finalization.");
    status := Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize
      (profile_fixture);
    assert_status
      (reporter, status, Clair.Status.OK,
       "The host must destroy the Skia Profile after Runtime finalization.");
    status := Guiyom.Display.Reference_Provider.destroy_provider (owner);
    assert_status
      (reporter, status, Clair.Status.OK,
       "The host must destroy the reference Display Provider after Runtime " &
       "finalization.");
  exception
    when others =>
      cleanup (session, runtime, profile_fixture, owner);
      raise;
  end test_session_holds_runtime_lease;

  procedure test_initialization_failure_releases_runtime_lease
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime : aliased Guiyom.Runtime.Context;
    session : Guiyom.Session.Context;
    owner   : Guiyom.Display.Reference_Provider.Provider_Owner;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    raised  : Boolean := False;
    status  : Clair.Status.Code;
  begin
    status := Guiyom.Display.Reference_Provider.create_provider (owner);
    assert_status
      (reporter, status, Clair.Status.OK,
       "The rollback test must create an explicit reference Display Provider " &
       "Owner.");

    status := Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize
      (profile_fixture);
    assert_status
      (reporter, status, Clair.Status.OK,
       "The test must create an owner-local Skia Rendering Profile.");

    status := Guiyom.Runtime.initialize
      (runtime,
       Guiyom.Display.Reference_Provider.get_provider (owner),
       Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile (profile_fixture));
    assert_status
      (reporter,
       status,
       Clair.Status.OK,
       "The failure test Runtime must initialize.");

    Guiyom.Session.Tester.fail_display_creation_after_channels_once (session);

    begin
      Guiyom.Session.initialize (session, runtime);
    exception
      when Storage_Error =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised,
       True,
       "Injected display creation failure must abort Session initialization.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Runtime.get_active_session_count (runtime),
       0,
       "Failed Session initialization must roll back its Runtime lease.");

    assert_closed_session_finalize_rejected
      (reporter,
       session,
       "Finalization after completed initialization rollback must be " &
       "rejected.");

    status := Guiyom.Runtime.shutdown (runtime);
    assert_status
      (reporter,
       status,
       Clair.Status.OK,
       "Runtime shutdown must succeed after Session rollback.");

    status := Guiyom.Runtime.finalize (runtime);
    assert_status
      (reporter,
       status,
       Clair.Status.OK,
       "Runtime finalization must succeed after Session rollback.");
    status := Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize
      (profile_fixture);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Rollback cleanup must destroy the owner-local Skia Profile.");
    status := Guiyom.Display.Reference_Provider.destroy_provider (owner);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Rollback cleanup must leave the reference Display Provider " &
       "destroyable.");
  exception
    when others =>
      cleanup (session, runtime, profile_fixture, owner);
      raise;
  end test_initialization_failure_releases_runtime_lease;

  procedure test_unready_runtime_is_rejected
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime : aliased Guiyom.Runtime.Context;
    session : Guiyom.Session.Context;
    raised  : Boolean := False;
  begin
    begin
      Guiyom.Session.initialize (session, runtime);
    exception
      when Program_Error =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised,
       True,
       "Session initialization must reject an unready Runtime.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Runtime.get_active_session_count (runtime),
       0,
       "Rejected Runtime acquisition must not publish a Session lease.");

    assert_closed_session_finalize_rejected
      (reporter,
       session,
       "Finalization of a Session that never opened must be rejected.");
  exception
    when others =>
      declare
        owner : Guiyom.Display.Reference_Provider.Provider_Owner;
        profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
      begin
        cleanup (session, runtime, profile_fixture, owner);
      end;
      raise;
  end test_unready_runtime_is_rejected;

  procedure test_window_repaint_survives_event_queue_saturation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    owner   : Guiyom.Display.Reference_Provider.Provider_Owner;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    window  : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    filler : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion, others => <>);
    saturated : Boolean := False;
    remaining : Guiyom.Events.Event;
    found     : Boolean := False;
    status    : Clair.Status.Code;

    procedure drain_queue is
    begin
      loop
        Guiyom.Session.Tester.dequeue_raw_event_for_test
          (session, remaining, found);
        exit when not found;
      end loop;
    end drain_queue;

    procedure cleanup_local is
    begin
      begin
        drain_queue;
      exception
        when others =>
          null;
      end;

      if not window.is_null then
        begin
          Guiyom.Widget.Window.destroy (window);
        exception
          when others =>
            null;
        end;
      end if;
      cleanup (session, runtime, profile_fixture, owner);
    end cleanup_local;
  begin
    status := Guiyom.Display.Reference_Provider.create_provider (owner);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Saturated repaint test must create the reference Display Provider.");

    status := Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize
      (profile_fixture);
    assert_status
      (reporter, status, Clair.Status.OK,
       "The test must create an owner-local Skia Rendering Profile.");

    status := Guiyom.Runtime.initialize
      (runtime,
       Guiyom.Display.Reference_Provider.get_provider (owner),
       Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile (profile_fixture));
    assert_status
      (reporter, status, Clair.Status.OK,
       "Saturated repaint test Runtime must initialize.");

    Guiyom.Session.initialize (session, runtime);
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(100),
                    height => Guiyom.Extent(100)),
                 title               => "Saturated Repaint");

    Guiyom.Widget.Window.Tester.clear_pending_work_for_test (window);
    Guiyom.Session.Tester.saturate_event_queue_for_test
      (session, filler, saturated);

    Clair.Test.Assertions.assert_true
      (reporter, saturated,
       "Repaint fixture must saturate ordinary Session event admission.");

    window.repaint;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_paint_pending (window),
       "Window repaint obligation must survive Session event queue " &
       "saturation.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.window_visual_pending_for_test (session),
       "Saturated Window repaint must retain one exact Session-targeted " &
       "visual obligation.");

    -- Ordinary FIFO receives one bounded turn, then exact Window visual work
    -- executes independently of the remaining saturated backlog.
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_paint_pending (window),
       "First saturated opportunity must preserve paint while FIFO progresses.");

    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.is_paint_pending (window) and then
       not Guiyom.Session.Tester.window_visual_pending_for_test (session),
       "Second saturated opportunity must dispatch only the exact Window " &
       "visual obligation.");

    Guiyom.Session.Tester.dequeue_raw_event_for_test
      (session, remaining, found);
    Clair.Test.Assertions.assert_true
      (reporter,
       found and then remaining.kind = Guiyom.Events.Mouse_Motion,
       "Targeted visual dispatch must leave unrelated FIFO backlog intact.");

    drain_queue;
    Guiyom.Widget.Window.destroy (window);
    Guiyom.Session.finalize (session);
    status := Guiyom.Runtime.shutdown (runtime);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Saturated repaint test Runtime shutdown must succeed.");
    status := Guiyom.Runtime.finalize (runtime);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Saturated repaint test Runtime finalization must succeed.");
    status := Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize
      (profile_fixture);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Saturated repaint test Profile destruction must succeed.");
    status := Guiyom.Display.Reference_Provider.destroy_provider (owner);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Saturated repaint reference Display Provider must remain destroyable.");
  exception
    when others =>
      cleanup_local;
      raise;
  end test_window_repaint_survives_event_queue_saturation;

  procedure test_window_repaint_during_paint_is_rearmed
    (reporter : in out Clair.Test.Reporter.Context)
  is
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    owner   : Guiyom.Display.Reference_Provider.Provider_Owner;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    window  : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    status     : Clair.Status.Code;
    reschedule : Boolean;

    procedure cleanup_local is
    begin
      if not window.is_null then
        begin
          Guiyom.Widget.Window.destroy (window);
        exception
          when others =>
            null;
        end;
      end if;
      cleanup (session, runtime, profile_fixture, owner);
    end cleanup_local;
  begin
    status := Guiyom.Display.Reference_Provider.create_provider (owner);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Paint race test must create the reference Display Provider.");

    status := Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize
      (profile_fixture);
    assert_status
      (reporter, status, Clair.Status.OK,
       "The test must create an owner-local Skia Rendering Profile.");

    status := Guiyom.Runtime.initialize
      (runtime,
       Guiyom.Display.Reference_Provider.get_provider (owner),
       Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile (profile_fixture));
    assert_status
      (reporter, status, Clair.Status.OK,
       "Paint race test Runtime must initialize.");

    Guiyom.Session.initialize (session, runtime);
    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(100),
                    height => Guiyom.Extent(100)),
                 title               => "Paint Race");

    Guiyom.Widget.Window.Tester.clear_pending_work_for_test (window);
    Guiyom.Widget.Window.Tester.begin_paint_attempt_for_test (window);
    window.repaint;
    window.repaint;
    window.repaint;
    reschedule :=
      Guiyom.Widget.Window.Tester.complete_submitted_paint_for_test (window);

    Clair.Test.Assertions.assert_true
      (reporter, reschedule,
       "Invalidates arriving during paint must rearm one later paint.");

    if reschedule then
      window.repaint;
    end if;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.is_paint_pending (window),
       "Rearmed paint must remain pending after the current paint completes.");

    Guiyom.Widget.Window.Tester.begin_paint_attempt_for_test (window);
    reschedule :=
      Guiyom.Widget.Window.Tester.complete_submitted_paint_for_test (window);
    Clair.Test.Assertions.assert_true
      (reporter, not reschedule,
       "A clean follow-up paint must consume the bounded rearm obligation.");

    Guiyom.Widget.Window.destroy (window);
    Guiyom.Session.finalize (session);
    status := Guiyom.Runtime.shutdown (runtime);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Paint race test Runtime shutdown must succeed.");
    status := Guiyom.Runtime.finalize (runtime);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Paint race test Runtime finalization must succeed.");
    status := Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize
      (profile_fixture);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Paint race test Profile destruction must succeed.");
    status := Guiyom.Display.Reference_Provider.destroy_provider (owner);
    assert_status
      (reporter, status, Clair.Status.OK,
       "Paint race reference Display Provider must remain destroyable.");
  exception
    when others =>
      cleanup_local;
      raise;
  end test_window_repaint_during_paint_is_rearmed;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Session holds one Runtime generation lease",
       test_session_holds_runtime_lease'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Session initialization rollback releases Runtime lease",
       test_initialization_failure_releases_runtime_lease'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Session rejects an unready Runtime",
       test_unready_runtime_is_rejected'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window repaint survives event queue saturation",
       test_window_repaint_survives_event_queue_saturation'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window repaint during paint is rearmed",
       test_window_repaint_during_paint_is_rearmed'access);
  end run;

end Tests.Session_Runtime;

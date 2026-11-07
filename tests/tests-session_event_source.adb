-- ============================================================================
-- tests-session_event_source.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Event_Loop_Test_Support;
with Ada.Exceptions;
with Ada.Text_IO;
with Ada.Real_Time;
with Guiyom.Display;
with Guiyom.Display_Commands;
with Guiyom.Events;
with Clair.Event_Loop;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Display.Reference_Provider;
with Guiyom.Rendering_Profile.Skia;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Runtime;
with Guiyom.Session;
with Guiyom.Session.Event_Source;
with Guiyom.Session.Tester;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session_Internals;
with Guiyom.Protocol.Window_Control;
with Guiyom.Snapshot;
with Guiyom.Widget;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;

package body Tests.Session_Event_Source is

  use type Clair.Status.Code;
  use type Ada.Real_Time.Time;
  use type Guiyom.Coord;
  use type Guiyom.Window_Identity;
  use type Guiyom.Display_Commands.Command_Access;
  use type Guiyom.Display_Commands.Kind;
  use type Guiyom.Runtime.State;

  type Test_Fixture is limited record
    main_loop       : aliased Clair.Event_Loop.Context;
    display_owner   : Guiyom.Display.Reference_Provider.Provider_Owner;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    runtime         : aliased Guiyom.Runtime.Context;
    session         : aliased Guiyom.Session.Context;
    event_source    : Guiyom.Session.Event_Source.Context;
    loop_ready      : Boolean := False;
    provider_ready  : Boolean := False;
    profile_ready     : Boolean := False;
    runtime_ready   : Boolean := False;
    session_ready   : Boolean := False;
    source_ready    : Boolean := False;
    control_processing_paused : Boolean := False;
  end record;

  procedure require_ok
    (status  : Clair.Status.Code;
     message : String) is
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with message;
    end if;
  end require_ok;

  procedure initialize_fixture (fixture : in out Test_Fixture)
  is
    status : Clair.Status.Code;
    dispatched : Boolean;
  begin
    status := Clair.Event_Loop.initialize (fixture.main_loop);
    require_ok (status, "Session Event Source event loop initialization " &
                        "failed");
    fixture.loop_ready := True;

    status := Guiyom.Display.Reference_Provider.create_provider
      (fixture.display_owner);
    require_ok (status, "Session Event Source reference provider creation " &
                        "failed");
    fixture.provider_ready := True;

    status := Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize
      (fixture.profile_fixture);
    require_ok (status, "Session Event Source Skia profile creation failed");
    fixture.profile_ready := True;

    status := Guiyom.Runtime.initialize
      (fixture.runtime,
       Guiyom.Display.Reference_Provider.get_provider (fixture.display_owner),
       Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile
         (fixture.profile_fixture));
    require_ok (status, "Session Event Source Runtime initialization failed");
    fixture.runtime_ready := True;

    Guiyom.Session.initialize (fixture.session, fixture.runtime);
    fixture.session_ready := True;

    Guiyom.Display.Reference_Provider.pause_control_processing
      (Guiyom.Session.Widget_Bridge.get_display (fixture.session).all);
    fixture.control_processing_paused := True;

    fixture.source_ready := True; -- Cleanup obligation includes failed registration.
    status := Guiyom.Session.Event_Source.register
      (fixture.event_source,
       fixture.main_loop'unchecked_access,
       fixture.session'unchecked_access);
    require_ok (status, "Session Event Source registration failed");

    -- Native waits may enqueue their initial IOCP opportunity asynchronously.
    -- Witness bootstrap before any test seeds the condition under observation.
    status := Clair.Event_Loop.iterate (fixture.main_loop, 1_000, dispatched);
    require_ok (status, "Session Event Source bootstrap iteration failed");
    if not dispatched then
      raise Program_Error with "Session Event Source bootstrap did not dispatch";
    end if;
  end initialize_fixture;

  procedure cleanup (fixture : in out Test_Fixture)
  is
    status : Clair.Status.Code;
  begin
    if fixture.source_ready then
      status := Guiyom.Event_Loop_Test_Support.unregister_or_fail_stop (fixture.event_source);
      require_ok (status, "Session Event Source removal failed");
      fixture.source_ready := False;
    end if;

    if fixture.session_ready then
      if fixture.control_processing_paused then
        Guiyom.Display.Reference_Provider.resume_control_processing
          (Guiyom.Session.Widget_Bridge.get_display (fixture.session).all);
        fixture.control_processing_paused := False;
      end if;
      Guiyom.Session.finalize (fixture.session);
      fixture.session_ready := False;
    end if;

    if fixture.runtime_ready then
      if Guiyom.Runtime.get_state (fixture.runtime) = Guiyom.Runtime.Ready then
        status := Guiyom.Runtime.shutdown (fixture.runtime);
        require_ok (status, "Session Event Source Runtime shutdown failed");
      end if;
      status := Guiyom.Runtime.finalize (fixture.runtime);
      require_ok (status, "Session Event Source Runtime finalization failed");
      fixture.runtime_ready := False;
    end if;

    if fixture.profile_ready then
      status := Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize
        (fixture.profile_fixture);
      require_ok (status, "Session Event Source Skia profile destruction failed");
      fixture.profile_ready := False;
    end if;

    if fixture.provider_ready then
      status := Guiyom.Display.Reference_Provider.destroy_provider
        (fixture.display_owner);
      require_ok (status, "Session Event Source provider destruction failed");
      fixture.provider_ready := False;
    end if;

    if fixture.loop_ready then
      status := Clair.Event_Loop.finalize (fixture.main_loop);
      require_ok (status, "Session Event Source event loop finalization " &
                          "failed");
      fixture.loop_ready := False;
    end if;
  end cleanup;

  procedure drain_immediate_opportunities
    (fixture : in out Test_Fixture)
  is
    dispatched : Boolean;
    status     : Clair.Status.Code;
  begin
    for attempt in 1 .. 8 loop
      status := Clair.Event_Loop.iterate (fixture.main_loop, 0, dispatched);
      require_ok (status, "Session Event Source drain iteration failed");
      if not dispatched then
        return;
      end if;
    end loop;

    raise Program_Error with
      "Session Event Source did not become quiescent within bounded drain";
  end drain_immediate_opportunities;

  procedure idle_session_event_source_quiesces
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
  begin
    initialize_fixture (fixture);
    Guiyom.Session.Tester.drain_control_commands_for_test (fixture.session);
    drain_immediate_opportunities (fixture);
    Clair.Test.Assertions.assert_true
      (reporter, True,
       "idle Session Event Source must quiesce after bounded startup work");
    cleanup (fixture);
  exception
    when others =>
      cleanup (fixture);
      raise;
  end idle_session_event_source_quiesces;

  procedure blocked_control_publication_does_not_self_spin
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture    : Test_Fixture;
    dispatched : Boolean;
    status     : Clair.Status.Code;
    command    : Guiyom.Display_Commands.Command_Access := null;
    found      : Boolean := False;

    procedure release_command is
    begin
      if command /= null then
        Guiyom.Display_Commands.release (command);
      end if;
    end release_command;
  begin
    initialize_fixture (fixture);
    Guiyom.Session.Tester.drain_control_commands_for_test (fixture.session);
    drain_immediate_opportunities (fixture);

    Guiyom.Session.Tester.seed_blocked_control_publication_for_test
      (fixture.session);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.control_publication_is_pending_for_test
         (fixture.session),
       "fixture must retain staged control work behind an occupied ready slot");

    Guiyom.Session.Tester.request_maintenance_wakeup_for_test (fixture.session);
    status := Clair.Event_Loop.iterate (fixture.main_loop, 1_000, dispatched);
    require_ok (status, "blocked control publication trigger iteration failed");
    Clair.Test.Assertions.assert_true
      (reporter, dispatched,
       "blocked control publication fixture must receive its trigger " &
       "opportunity");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.control_publication_is_pending_for_test
         (fixture.session),
       "blocked publication must retain staged producer work");

    status := Clair.Event_Loop.iterate (fixture.main_loop, 0, dispatched);
    require_ok
      (status, "blocked control publication quiescence iteration failed");
    Clair.Test.Assertions.assert_false
      (reporter, dispatched,
       "blocked control publication must wait for consumer progress instead " &
       "of self-rearming the Session loop");

    Guiyom.Session.Tester.take_control_command_for_test
      (fixture.session, command, found);
    Clair.Test.Assertions.assert_true
      (reporter, found and then command /= null,
       "consumer progress fixture must claim the occupied ready buffer");
    release_command;

    status := Clair.Event_Loop.iterate (fixture.main_loop, 1_000, dispatched);
    require_ok (status, "consumer progress continuation iteration failed");
    Clair.Test.Assertions.assert_true
      (reporter, dispatched,
       "consumer capacity return must wake one producer continuation");
    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Session.Tester.control_publication_is_pending_for_test
         (fixture.session),
       "consumer progress continuation must publish retained staged work");

    Guiyom.Session.Tester.take_control_command_for_test
      (fixture.session, command, found);
    Clair.Test.Assertions.assert_true
      (reporter, found and then command /= null,
       "resumed publication must become consumable exactly once");
    release_command;

    status := Clair.Event_Loop.iterate (fixture.main_loop, 0, dispatched);
    require_ok (status, "post-progress quiescence iteration failed");
    Clair.Test.Assertions.assert_false
      (reporter, dispatched,
       "consumer progress without a publication resume request must not wake " &
       "Session");

    cleanup (fixture);
  exception
    when others =>
      release_command;
      cleanup (fixture);
      raise;
  end blocked_control_publication_does_not_self_spin;

  procedure snapshot_recovery_waits_for_consumer_capacity_return
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture    : Test_Fixture;
    dispatched : Boolean;
    status     : Clair.Status.Code;
    command    : Guiyom.Display_Commands.Command_Access := null;
    found      : Boolean := False;

    procedure release_command is
    begin
      if command /= null then
        Guiyom.Display_Commands.release (command);
      end if;
    end release_command;
  begin
    initialize_fixture (fixture);
    Guiyom.Session.Tester.drain_control_commands_for_test (fixture.session);
    drain_immediate_opportunities (fixture);

    -- Keep one ready token and a full staged buffer, then force the first
    -- current-state replacement attempt to fail. This crosses the same
    -- append_command saturation boundary used by production callers.
    Guiyom.Session.Tester.seed_blocked_control_publication_for_test
      (fixture.session);
    Guiyom.Session.Tester.fail_next_snapshot_recovery_publish
      (fixture.session);
    Guiyom.Session.Tester.trigger_control_saturation_snapshot_for_test
      (fixture.session);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.snapshot_recovery_is_pending
         (fixture.session) and then
       Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
         (fixture.session) = 1 and then
       Guiyom.Session.Tester.snapshot_recovery_publish_success_count
         (fixture.session) = 0,
       "failed snapshot replacement must retain one bounded Session retry");

    status := Clair.Event_Loop.iterate (fixture.main_loop, 0, dispatched);
    require_ok (status, "snapshot retry quiescence iteration failed");
    Clair.Test.Assertions.assert_false
      (reporter, dispatched,
       "pending snapshot retry must not poll or self-signal before consumer " &
       "capacity returns");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.snapshot_recovery_is_pending (fixture.session)
       and then Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
         (fixture.session) = 1
       and then Guiyom.Session.Tester.snapshot_recovery_publish_success_count
         (fixture.session) = 0,
       "No snapshot retry attempt may occur before consumer capacity returns");

    Guiyom.Session.Tester.take_control_command_for_test
      (fixture.session, command, found);
    Clair.Test.Assertions.assert_true
      (reporter, found and then command /= null,
       "consumer must be able to claim the occupied ready token");
    release_command;

    status := Clair.Event_Loop.iterate (fixture.main_loop, 1_000, dispatched);
    require_ok (status, "snapshot capacity-return continuation failed");
    Clair.Test.Assertions.assert_true
      (reporter, dispatched,
       "consumer capacity return must wake the pending snapshot retry");
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Session.Tester.snapshot_recovery_is_pending
         (fixture.session) and then
       Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
         (fixture.session) = 2 and then
       Guiyom.Session.Tester.snapshot_recovery_publish_success_count
         (fixture.session) = 1 and then
       not Guiyom.Session.Tester.control_publication_is_pending_for_test
         (fixture.session),
       "one capacity-return edge must publish one current-state snapshot and " &
       "supersede retained incremental staging");

    Guiyom.Session.Tester.take_control_command_for_test
      (fixture.session, command, found);
    Clair.Test.Assertions.assert_true
      (reporter,
       found and then command /= null and then
       command.kind = Guiyom.Display_Commands.Snapshot_Recovery,
       "resumed control publication must expose the replacement snapshot");
    release_command;

    status := Clair.Event_Loop.iterate (fixture.main_loop, 0, dispatched);
    require_ok (status, "snapshot post-resume quiescence iteration failed");
    Clair.Test.Assertions.assert_false
      (reporter, dispatched,
       "successful snapshot retry must not leave a synthetic Session wakeup");

    cleanup (fixture);
  exception
    when others =>
      release_command;
      cleanup (fixture);
      raise;
  end snapshot_recovery_waits_for_consumer_capacity_return;


  procedure pause_replacement_reference_consumer
    (display : in out Guiyom.Display.Context'class) is
  begin
    Guiyom.Display.Reference_Provider.pause_control_processing (display);
  end pause_replacement_reference_consumer;

  procedure reconnect_snapshot_waits_for_real_capacity_return
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    window : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    identity : Guiyom.Window_Identity;
    command : Guiyom.Display_Commands.Command_Access := null;
    found : Boolean := False;
    baseline_attempt, baseline_success : Natural;
    deadline : Ada.Real_Time.Time;

    procedure release_command is
    begin
      if command /= null then
        Guiyom.Display_Commands.release (command);
      end if;
    end release_command;

    procedure finish_fixture is
    begin
      release_command;
      if fixture.session_ready then
        Guiyom.Session.Tester.set_display_startup_hook
          (fixture.session, null);
      end if;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if fixture.session_ready then
        Guiyom.Session.Tester.drain_control_commands_for_test
          (fixture.session);
      end if;
      cleanup (fixture);
    end finish_fixture;
  begin
    initialize_fixture (fixture);
    window := Guiyom.Widget.Window.create
      (fixture.session'unchecked_access, (220, 120),
       "Native source replacement capacity retry");
    window.set_visible (True);
    identity := Guiyom.Widget.Window.Tester.identity_for_test (window);
    Guiyom.Session.Tester.drain_control_commands_for_test (fixture.session);
    drain_immediate_opportunities (fixture);

    -- The old and new Reference consumers are paused. A real ready token
    -- and staged work precede the deliberately failed snapshot replacement.
    Guiyom.Session.Tester.set_display_startup_hook
      (fixture.session, pause_replacement_reference_consumer'Access);
    Guiyom.Session.Tester.seed_blocked_control_publication_for_test
      (fixture.session);
    Guiyom.Session.Tester.fail_next_snapshot_recovery_publish
      (fixture.session);
    baseline_attempt :=
      Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
        (fixture.session);
    baseline_success :=
      Guiyom.Session.Tester.snapshot_recovery_publish_success_count
        (fixture.session);
    Guiyom.Display.Reference_Provider.crash_backend_for_test
      (Guiyom.Session.Widget_Bridge.get_display (fixture.session).all);
    deadline := Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (5.0);
    while Ada.Real_Time.Clock < deadline loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test
        (fixture.session);
      exit when
        Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
          (fixture.session) > baseline_attempt;
      delay 0.01;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
         (fixture.session) = baseline_attempt + 1 and then
       Guiyom.Session.Tester.snapshot_recovery_publish_success_count
         (fixture.session) = baseline_success and then
       Guiyom.Session.Tester.snapshot_recovery_is_pending
         (fixture.session) and then
       Guiyom.Session.Tester.native_source_invalidated_for_test
         (fixture.session) and then
       not Guiyom.Session.Tester.display_instance_is_absent_for_test
         (fixture.session),
       "reconnected Display must retain pending restoration and native fence");

    for turn in 1 .. 5 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test
        (fixture.session);
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
         (fixture.session) = baseline_attempt + 1,
       "pending snapshot must not retry without a consumer capacity edge");

    Guiyom.Session.Tester.take_control_command_for_test
      (fixture.session, command, found);
    Clair.Test.Assertions.assert_true
      (reporter,
       found and then command /= null and then
       command.kind = Guiyom.Display_Commands.Quit,
       "real ready token must be returned by the existing DCTR consumer");
    release_command;

    Guiyom.Session.Tester.process_event_queue_opportunity_for_test
      (fixture.session);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count
         (fixture.session) = baseline_attempt + 2 and then
       Guiyom.Session.Tester.snapshot_recovery_publish_success_count
         (fixture.session) = baseline_success + 1 and then
       not Guiyom.Session.Tester.snapshot_recovery_is_pending
         (fixture.session) and then
       not Guiyom.Session.Tester.native_source_invalidated_for_test
         (fixture.session),
       "one capacity return must commit current snapshot and reopen input");

    Guiyom.Session.Tester.take_control_command_for_test
      (fixture.session, command, found);
    Clair.Test.Assertions.assert_true
      (reporter,
       found and then command /= null and then
       command.kind = Guiyom.Display_Commands.Snapshot_Recovery and then
       command.system_snapshot.count = 1 and then
       command.system_snapshot.windows(1).owner_identity = identity,
       "DCTR retry must contain the current LCBS Window identity");
    release_command;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.control_channel_is_empty_and_balanced_for_test
         (fixture.session),
       "DCTR retry must return every consumed command credit");
    finish_fixture;
  exception
    when others =>
      finish_fixture;
      raise;
  end reconnect_snapshot_waits_for_real_capacity_return;

  procedure hidden_modal_snapshot_survives_publish_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    first, second : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    before_hide, expected_first, expected_second : Guiyom.Snapshot.Window_Snapshot;
    command : Guiyom.Display_Commands.Command_Access := null;
    found, dispatched, first_found, second_found : Boolean := False;
    cleanup_attempted, uncertain : Boolean := False;
    status : Clair.Status.Code;
    use type Guiyom.Window_Handle;
    use type Guiyom.Protocol.Window_Control.Control_Revision;

    procedure release_command is
    begin
      if command /= null then
        uncertain := True;
        Guiyom.Display_Commands.release (command);
        uncertain := False;
      end if;
    end release_command;

    procedure finish is
    begin
      if cleanup_attempted or else uncertain then
        raise Program_Error with "Uncertain snapshot fixture cleanup cannot retry";
      end if;
      cleanup_attempted := True;
      release_command;
      if fixture.source_ready then
        uncertain := True;
        status := Guiyom.Event_Loop_Test_Support.unregister_or_fail_stop (fixture.event_source);
        require_ok (status, "Snapshot fixture source removal failed");
        fixture.source_ready := False; uncertain := False;
      end if;
      if fixture.session_ready then
        Guiyom.Session.Tester.drain_control_commands_for_test (fixture.session);
      end if;
      if not second.is_null then
        uncertain := True; Guiyom.Widget.Window.destroy (second); uncertain := False;
      end if;
      if not first.is_null then
        uncertain := True; Guiyom.Widget.Window.destroy (first); uncertain := False;
      end if;
      uncertain := True;
      cleanup (fixture);
      uncertain := False;
    end finish;
  begin
    initialize_fixture (fixture);
    first := Guiyom.Widget.Window.create
      (fixture.session'unchecked_access, (320, 200), "Hidden snapshot owner",
       dismissal_policy => Guiyom.Widget.Window.Hide_On_Close);
    second := Guiyom.Widget.Window.create
      (fixture.session'unchecked_access, (320, 200), "Modal gate successor",
       dismissal_policy => Guiyom.Widget.Window.Hide_On_Close);
    first.set_modal (True);
    second.set_modal (True);
    first.set_visible (True);
    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test (first, before_hide);
    Guiyom.Session.Tester.drain_control_commands_for_test (fixture.session);
    drain_immediate_opportunities (fixture);
    Guiyom.Session.Tester.seed_blocked_control_publication_for_test (fixture.session);
    Guiyom.Session.Tester.fill_control_staging_for_test (fixture.session);
    Guiyom.Session.Tester.fail_next_snapshot_recovery_publish (fixture.session);

    first.request_close;
    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test (first, expected_first);
    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test (second, expected_second);
    Clair.Test.Assertions.assert_true
      (reporter, not first.is_visible and then first.is_modal and then
       expected_first.handle = before_hide.handle and then
       expected_first.owner_identity = before_hide.owner_identity and then
       expected_first.control_revision > before_hide.control_revision and then
       Guiyom.Session.Tester.snapshot_recovery_is_pending (fixture.session) and then
       Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count (fixture.session) = 1 and then
       Guiyom.Session.Tester.snapshot_recovery_publish_success_count (fixture.session) = 0,
       "Failed publication retains committed Hide and one bounded snapshot retry");
    -- Hide may leave legitimate Window maintenance/visual work. Drain that
    -- bounded work without returning the paused consumer's occupied token.
    drain_immediate_opportunities (fixture);
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Session.Tester.snapshot_recovery_is_pending (fixture.session) and then
       Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count (fixture.session) = 1 and then
       Guiyom.Session.Tester.snapshot_recovery_publish_success_count (fixture.session) = 0,
       "Unrelated Window opportunities do not poll pending publication");
    status := Clair.Event_Loop.iterate (fixture.main_loop, 0, dispatched);
    require_ok (status, "Hidden snapshot pre-capacity opportunity failed");
    Clair.Test.Assertions.assert_false
      (reporter, dispatched, "Hidden snapshot retry does not self-spin before capacity returns");

    Guiyom.Session.Tester.take_control_command_for_test (fixture.session, command, found);
    Clair.Test.Assertions.assert_true
      (reporter, found and then command /= null, "Fixture consumes occupied ready token");
    release_command;
    status := Clair.Event_Loop.iterate (fixture.main_loop, 1_000, dispatched);
    require_ok (status, "Hidden snapshot capacity-return opportunity failed");
    Clair.Test.Assertions.assert_true
      (reporter, dispatched and then
       not Guiyom.Session.Tester.snapshot_recovery_is_pending (fixture.session) and then
       not Guiyom.Session.Tester.control_publication_is_pending_for_test (fixture.session) and then
       Guiyom.Session.Tester.snapshot_recovery_publish_attempt_count (fixture.session) = 2 and then
       Guiyom.Session.Tester.snapshot_recovery_publish_success_count (fixture.session) = 1,
       "One capacity edge publishes the current hidden snapshot exactly once");
    Guiyom.Session.Tester.take_control_command_for_test (fixture.session, command, found);
    if found and then command /= null and then
      command.kind = Guiyom.Display_Commands.Snapshot_Recovery
    then
      for index in 1 .. command.system_snapshot.count loop
        declare item : Guiyom.Snapshot.Window_Snapshot renames command.system_snapshot.windows (index);
        begin
          if item.owner_identity = expected_first.owner_identity then
            first_found := item.handle = expected_first.handle and then
              item.control_revision = expected_first.control_revision and then
              not item.is_visible and then item.is_modal;
          elsif item.owner_identity = expected_second.owner_identity then
            second_found := item.handle = expected_second.handle and then
              item.control_revision = expected_second.control_revision and then
              item.is_visible = expected_second.is_visible and then item.is_modal;
          end if;
        end;
      end loop;
    end if;
    Clair.Test.Assertions.assert_true
      (reporter, first_found and then second_found and then command /= null and then
       command.system_snapshot.count = 2,
       "Recovery preserves exact owner identities, current revisions and modal visibility");
    release_command;
    Guiyom.Session.Tester.take_control_command_for_test (fixture.session, command, found);
    Clair.Test.Assertions.assert_false
      (reporter, found, "Recovery leaves no duplicate incremental command");
    release_command;
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Session.Tester.control_channel_is_empty_and_balanced_for_test
         (fixture.session), "Recovery settles exact channel ownership");
    status := Clair.Event_Loop.iterate (fixture.main_loop, 0, dispatched);
    require_ok (status, "Hidden snapshot post-recovery opportunity failed");
    Clair.Test.Assertions.assert_false
      (reporter, dispatched, "Recovered hidden snapshot leaves no synthetic wakeup");
    second.set_visible (True);
    second.request_close;
    first.set_visible (True);
    Clair.Test.Assertions.assert_true
      (reporter, first.is_visible and then first.is_modal and then
       first.get_handle = expected_first.handle and then not second.is_visible,
       "Modal gate and retained identity remain reusable after publication recovery");
    finish;
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Session.is_closed (fixture.session),
       "Publication fixture Session closes after exact Window retirement");
  exception
    when primary : others =>
      declare saved : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence (saved, primary);
        if not cleanup_attempted and then not uncertain then
          begin finish;
          exception when secondary : others =>
            Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
              "Hidden snapshot cleanup failure: " & Ada.Exceptions.Exception_Information (secondary));
          end;
        end if;
        Ada.Exceptions.Reraise_Occurrence (saved);
      end;
  end hidden_modal_snapshot_survives_publish_failure;

  procedure snapshot_capture_failure_retry
    (reporter : in out Clair.Test.Reporter.Context;
     during_resume : Boolean;
     repeated_failure : Boolean := False;
     retire_before_retry : Boolean := False;
     shutdown_before_retry : Boolean := False;
     owner_startup_failure : Boolean := False;
     contract_failure_on_retry : Boolean := False;
     contract_failure_on_resume : Boolean := False;
     system_error_during_retry : Boolean := False)
  is
    fixture : Test_Fixture;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    saved : Guiyom.Session.Tester.Snapshot_Callback_Override;
    identity : Guiyom.Window_Identity;
    entry_state : Guiyom.Session.Tester.Window_Registry_Entry_Snapshot;
    expected : Guiyom.Snapshot.Window_Snapshot;
    command : Guiyom.Display_Commands.Command_Access := null;
    found : Boolean := False;
    accepted : Boolean := False;
    failed : Boolean := False;
    dispatched : Boolean := False;
    status : Clair.Status.Code;
    -- The Session recovery task invokes fail_capture; the test owner polls
    -- this counter from a different Ada task. Keep cross-task observation
    -- atomic without adding a second retry/capture authority.
    captures : Natural := 0 with Atomic;
    snapshots : Natural := 0;
    matched : Boolean := False;
    use type Guiyom.Protocol.Window_Control.Position_Control_Snapshot;

    procedure fail_capture
      (object : Guiyom.Widget.Widget_Access;
       lease : in out Guiyom.Session_Internals.Window_Call_Lease;
       item : out Guiyom.Snapshot.Window_Snapshot)
    is
      pragma Unreferenced (object, lease, item);
    begin
      captures := captures + 1;
      if contract_failure_on_retry and then captures > 1 then
        raise Program_Error with "fixture-owned snapshot contract violation";
      end if;
      raise Storage_Error with "fixture-owned snapshot capture failure";
    end fail_capture;

    procedure release_command is
    begin
      if command /= null then
        Guiyom.Display_Commands.release (command);
      end if;
    end release_command;

    procedure finish_fixture is
    begin
      Guiyom.Session.Tester.restore_snapshot_callback_for_test (saved);
      release_command;
      if fixture.session_ready then
        if not fixture.control_processing_paused then
          Guiyom.Display.Reference_Provider.pause_control_processing
            (Guiyom.Session.Widget_Bridge.get_display (fixture.session).all);
          fixture.control_processing_paused := True;
        end if;
        Guiyom.Session.Tester.drain_control_commands_for_test (fixture.session);
      end if;
      if not Guiyom.Widget.Window.is_null (window) then
        Guiyom.Widget.Window.destroy (window);
      end if;
      cleanup (fixture);
    end finish_fixture;
  begin
    initialize_fixture (fixture);
    Guiyom.Display.Reference_Provider.set_absolute_position_supported
      (Guiyom.Session.Widget_Bridge.get_display (fixture.session).all, True);
    window := Guiyom.Widget.Window.create
      (fixture.session'unchecked_access, (width => 160, height => 80),
       "Snapshot construction retry");
    identity := Guiyom.Widget.Window.Tester.identity_for_test (window);
    Guiyom.Session.Tester.drain_control_commands_for_test (fixture.session);
    drain_immediate_opportunities (fixture);
    Guiyom.Session.Tester.seed_blocked_control_publication_for_test
      (fixture.session);
    Guiyom.Session.Tester.fill_control_staging_for_test (fixture.session);

    if during_resume then
      Guiyom.Session.Tester.fail_next_snapshot_recovery_publish
        (fixture.session);
      accepted := window.request_position (-321, 456);
      Clair.Test.Assertions.assert_true
        (reporter, accepted, "position target must be admitted before resume failure");
    end if;

    if owner_startup_failure then
      Guiyom.Session.Tester.fail_next_display_recovery_task_allocation
        (fixture.session);
    end if;
    Guiyom.Session.Tester.replace_snapshot_callback_for_test
      (fixture.session, identity, fail_capture'unrestricted_access, saved);
    if during_resume then
      Guiyom.Session.Tester.take_control_command_for_test
        (fixture.session, command, found);
      Clair.Test.Assertions.assert_true
        (reporter, found and then command /= null,
         "resume failure fixture must claim the occupied ready token");
      release_command;
      status := Clair.Event_Loop.iterate (fixture.main_loop, 1_000, dispatched);
      failed := status = Clair.Status.CALLBACK_FAILED;
      Clair.Test.Assertions.assert_true
        (reporter, status = Clair.Status.OK or else failed,
         "resume capture failure must remain a classified callback outcome");
    else
      begin
        accepted := window.request_position (-321, 456);
      exception
        when error : Storage_Error =>
          failed := Ada.Exceptions.Exception_Message (error) =
            "fixture-owned snapshot capture failure";
      end;
      Clair.Test.Assertions.assert_true
        (reporter, failed, "synchronous capture failure must preserve Storage_Error");
    end if;
    if contract_failure_on_retry then
      if contract_failure_on_resume then
        Guiyom.Session.Tester.take_control_command_for_test
          (fixture.session, command, found);
        Clair.Test.Assertions.assert_true
          (reporter, found and then command /= null,
           "internal resume failure must start from a real capacity edge");
        release_command;
      end if;
      declare
        -- An event-loop opportunity may return early on unrelated events.
        -- Wait for the sole recovery owner's real tick, not four calls.
        deadline : constant Ada.Real_Time.Time :=
          Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (3.5);
      begin
        while captures < 2 and then Ada.Real_Time.Clock < deadline loop
          status := Clair.Event_Loop.iterate (fixture.main_loop, 500, dispatched);
          exit when captures >= 2;
          require_ok (status, "waiting for classified snapshot contract failure");
        end loop;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, captures = 2 and then
         status = Clair.Status.CALLBACK_FAILED and then
         not Guiyom.Session.Tester.display_recovery_transition_is_active
           (fixture.session) and then
         not Guiyom.Session.Tester.snapshot_recovery_is_pending
           (fixture.session) and then
         (not contract_failure_on_resume or else
          Guiyom.Session.Tester.display_recovery_attempt_count
            (fixture.session) = 0),
         "snapshot contract violation must escape and stop every retry owner" &
         "; captures=" & captures'Image & "; status=" & status'Image &
         "; active=" & Guiyom.Session.Tester.display_recovery_transition_is_active
           (fixture.session)'Image &
         "; pending=" & Guiyom.Session.Tester.snapshot_recovery_is_pending
           (fixture.session)'Image &
         "; attempts=" & Guiyom.Session.Tester.display_recovery_attempt_count
           (fixture.session)'Image);
      -- Deliberately create a late capacity edge while the fixture callback
      -- still rejects capture. It must not revive cancelled snapshot authority.
      Guiyom.Session.Tester.drain_control_commands_for_test (fixture.session);
      Guiyom.Session.Tester.seed_blocked_control_publication_for_test
        (fixture.session);
      Guiyom.Session.Tester.take_control_command_for_test
        (fixture.session, command, found);
      Clair.Test.Assertions.assert_true
        (reporter, found and then command /= null,
         "contract failure fixture must return occupied channel capacity");
      release_command;
      status := Clair.Event_Loop.iterate (fixture.main_loop, 1_000, dispatched);
      require_ok (status, "late capacity edge after snapshot contract failure");
      Clair.Test.Assertions.assert_true
        (reporter, captures = 2 and then
         not Guiyom.Session.Tester.snapshot_recovery_is_pending
           (fixture.session),
         "late capacity return must not retry an internal snapshot violation");
      finish_fixture;
      return;
    end if;
    if repeated_failure then
      declare
        -- The sole recovery owner emits one tick per real second. Counting
        -- six event-loop iterate calls is not a 3-second observation: each
        -- call can return early on unrelated Session/WM activity.
        deadline : constant Ada.Real_Time.Time :=
          Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (3.5);
      begin
        while captures < 3 and then Ada.Real_Time.Clock < deadline loop
          status := Clair.Event_Loop.iterate (fixture.main_loop, 500, dispatched);
          require_ok (status, "repeated capture failure must retain the event source");
        end loop;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, captures = 3 and then
         Guiyom.Session.Tester.display_recovery_task_start_count
           (fixture.session) = 1,
         "repeated capture failures must reuse one periodic recovery owner"
         & " captures=" & captures'Image
         & " starts=" &
           Natural'Image
             (Guiyom.Session.Tester.display_recovery_task_start_count
                (fixture.session))
         & " attempts=" &
           Natural'Image
             (Guiyom.Session.Tester.display_recovery_attempt_count
                (fixture.session)));
      status := Clair.Event_Loop.iterate (fixture.main_loop, 0, dispatched);
      require_ok (status, "repeated capture failure quiescence failed");
      Clair.Test.Assertions.assert_false
        (reporter, dispatched, "capture allocation failure must not self-spin");
    end if;
    Guiyom.Session.Tester.restore_snapshot_callback_for_test (saved);
    Guiyom.Session.Tester.capture_window_registry_entry_for_test
      (fixture.session, identity, entry_state);
    Clair.Test.Assertions.assert_true
      (reporter, captures = (if repeated_failure then 3 else 1) and then
       entry_state.generation_matches and then
       entry_state.active_call_count = 0,
       "real snapshot builder must release its exact Window call after capture failure");
    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test (window, expected);
    Clair.Test.Assertions.assert_true
      (reporter, expected.position_control.target.present and then
       expected.position_control.target.value.x = -321 and then
       expected.position_control.target.value.y = 456,
       "failed command publication must retain the committed logical target");
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Session.Tester.snapshot_recovery_is_pending (fixture.session),
       "capture failure must retain a durable Session snapshot obligation");

    if system_error_during_retry then
      declare
        prior_instance : constant Natural :=
          Guiyom.Display.Reference_Provider.instance_identity
            (Guiyom.Session.Widget_Bridge.get_display (fixture.session).all);
        changed : Boolean := False;
      begin
        -- A real System_Error must promote restoration to full reconnect,
        -- reusing the same owner instead of merely recapturing healthy state.
        Guiyom.Session.Tester.enqueue_raw_event_for_test
          (fixture.session,
           (kind => Guiyom.Events.System_Error, others => <>), accepted);
        Clair.Test.Assertions.assert_true
          (reporter, accepted, "system failure must enter the Session event queue");
        fixture.control_processing_paused := False;
        for attempt in 1 .. 6 loop
          status := Clair.Event_Loop.iterate (fixture.main_loop, 500, dispatched);
          require_ok (status, "system failure must supersede snapshot restoration");
          changed := Guiyom.Display.Reference_Provider.instance_identity
            (Guiyom.Session.Widget_Bridge.get_display (fixture.session).all) /=
              prior_instance;
          exit when changed;
        end loop;
        Guiyom.Display.Reference_Provider.pause_control_processing
          (Guiyom.Session.Widget_Bridge.get_display (fixture.session).all);
        fixture.control_processing_paused := True;
        Clair.Test.Assertions.assert_true
          (reporter, changed and then
           not Guiyom.Session.Tester.snapshot_recovery_is_pending
             (fixture.session) and then
           Guiyom.Session.Tester.snapshot_recovery_publish_success_count
             (fixture.session) = 1 and then
           Guiyom.Session.Tester.display_recovery_task_start_count
             (fixture.session) = 1,
           "new system failure must reconnect and restore using the existing retry owner");
      end;
      finish_fixture;
      return;
    end if;

    if owner_startup_failure then
      Clair.Test.Assertions.assert_true
        (reporter, failed and then
         not Guiyom.Session.Tester.display_recovery_transition_is_active
           (fixture.session) and then
         not Guiyom.Session.Tester.has_live_display_recovery_task
           (fixture.session),
         "failed retry-owner startup must preserve original failure without advertising scheduled recovery");
      finish_fixture;
      return;
    end if;

    if shutdown_before_retry then
      finish_fixture;
      Clair.Test.Assertions.assert_true
        (reporter, Guiyom.Session.is_closed (fixture.session) and then
         not Guiyom.Session.Tester.has_live_display_recovery_task (fixture.session),
         "Session shutdown must cancel and join snapshot retry ownership");
      return;
    elsif retire_before_retry then
      Guiyom.Widget.Window.destroy (window);
    end if;

    if not during_resume then
      Guiyom.Session.Tester.take_control_command_for_test
        (fixture.session, command, found);
      Clair.Test.Assertions.assert_true
        (reporter, found and then command /= null,
         "initial failure fixture must return real consumer capacity");
      release_command;
    end if;
    -- No new GUI request and no synthetic recovery event: only real capacity
    -- return or the existing bounded recovery scheduler may restore the target.
    for attempt in 1 .. 6 loop
      status := Clair.Event_Loop.iterate (fixture.main_loop, 500, dispatched);
      require_ok (status, "capture failure retry event-loop iteration failed");
      loop
        Guiyom.Session.Tester.take_control_command_for_test
          (fixture.session, command, found);
        exit when not found;
        if command /= null and then
           command.kind = Guiyom.Display_Commands.Snapshot_Recovery
        then
          snapshots := snapshots + 1;
          matched := (if retire_before_retry then
            command.system_snapshot.count = 0 else
            command.system_snapshot.count = 1 and then
            command.system_snapshot.windows(1).owner_identity = identity and then
            command.system_snapshot.windows(1).position_control =
              expected.position_control);
        end if;
        release_command;
      end loop;
      exit when snapshots > 0;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, snapshots = 1 and then matched and then
       not Guiyom.Session.Tester.snapshot_recovery_is_pending (fixture.session),
       "capture failure must eventually publish exactly one current-target snapshot without new GUI requests");
    Clair.Test.Assertions.assert_true
      (reporter, command = null and then
       Guiyom.Session.Tester.control_channel_is_empty_and_balanced_for_test
         (fixture.session),
       "snapshot consume/release must leave empty buffers and all three DCTR tokens accounted");
    drain_immediate_opportunities (fixture);
    declare
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (1.1);
      attempts_before : constant Natural :=
        Guiyom.Session.Tester.display_recovery_attempt_count (fixture.session);
      duplicate_seen : Boolean := False;
    begin
      while Ada.Real_Time.Clock < deadline loop
        status := Clair.Event_Loop.iterate (fixture.main_loop, 200, dispatched);
        require_ok (status, "post-success recovery owner observation failed");
        Guiyom.Session.Tester.take_control_command_for_test
          (fixture.session, command, found);
        duplicate_seen := duplicate_seen or else found;
        release_command;
      end loop;
      Clair.Test.Assertions.assert_false
        (reporter, duplicate_seen,
         "successful restoration must not publish a delayed duplicate");
      Clair.Test.Assertions.assert_true
        (reporter, Guiyom.Session.Tester.display_recovery_attempt_count
           (fixture.session) = attempts_before and then
         not Guiyom.Session.Tester.display_recovery_transition_is_active
           (fixture.session),
         "successful snapshot must leave its reusable timer owner inactive");
    end;
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Session.Tester.display_recovery_task_start_count
         (fixture.session) <= 1,
       "snapshot retry must reuse at most one Session recovery owner");
    finish_fixture;
  exception
    when others =>
      finish_fixture;
      raise;
  end snapshot_capture_failure_retry;

  procedure initial_snapshot_capture_failure
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    snapshot_capture_failure_retry (reporter, during_resume => False);
  end initial_snapshot_capture_failure;

  procedure resumed_snapshot_capture_failure
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    snapshot_capture_failure_retry (reporter, during_resume => True);
  end resumed_snapshot_capture_failure;

  procedure repeated_snapshot_capture_failure
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    snapshot_capture_failure_retry
      (reporter, during_resume => True, repeated_failure => True);
  end repeated_snapshot_capture_failure;

  procedure snapshot_retry_after_window_retirement
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    snapshot_capture_failure_retry
      (reporter, during_resume => True, retire_before_retry => True);
  end snapshot_retry_after_window_retirement;

  procedure snapshot_retry_cancelled_by_shutdown
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    snapshot_capture_failure_retry
      (reporter, during_resume => True, shutdown_before_retry => True);
  end snapshot_retry_cancelled_by_shutdown;

  procedure snapshot_retry_owner_startup_failure
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    snapshot_capture_failure_retry
      (reporter, during_resume => False, owner_startup_failure => True);
  end snapshot_retry_owner_startup_failure;

  procedure snapshot_resume_owner_startup_failure
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    snapshot_capture_failure_retry
      (reporter, during_resume => True, owner_startup_failure => True);
  end snapshot_resume_owner_startup_failure;

  procedure snapshot_retry_contract_failure
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    snapshot_capture_failure_retry
      (reporter, during_resume => True, contract_failure_on_retry => True);
  end snapshot_retry_contract_failure;

  procedure snapshot_resume_contract_failure
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    snapshot_capture_failure_retry
      (reporter, during_resume => False, contract_failure_on_retry => True,
       contract_failure_on_resume => True);
  end snapshot_resume_contract_failure;

  procedure system_failure_supersedes_snapshot_retry
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    snapshot_capture_failure_retry
      (reporter, during_resume => True, system_error_during_retry => True);
  end system_failure_supersedes_snapshot_retry;

  procedure repeated_processing_opportunities
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture    : Test_Fixture;
    dispatched : Boolean;
    status     : Clair.Status.Code;
  begin
    initialize_fixture (fixture);
    Guiyom.Session.Tester.request_maintenance_wakeup_for_test (fixture.session);
    status := Clair.Event_Loop.iterate (fixture.main_loop, 1_000, dispatched);
    require_ok (status, "first Session Event Source iteration failed");
    Clair.Test.Assertions.assert_true
      (reporter, dispatched,
       "first Session wakeup must dispatch through the target adapter");

    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Session.Tester.maintenance_wakeup_is_pending_for_test
         (fixture.session),
       "first Session wakeup must consume pending maintenance");

    Guiyom.Session.Tester.request_maintenance_wakeup_for_test (fixture.session);
    status := Clair.Event_Loop.iterate (fixture.main_loop, 1_000, dispatched);
    require_ok (status, "second Session Event Source iteration failed");
    Clair.Test.Assertions.assert_true
      (reporter, dispatched,
       "second Session wakeup must dispatch after adapter rearm");
    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Session.Tester.maintenance_wakeup_is_pending_for_test
         (fixture.session),
       "second Session wakeup must consume maintenance after rearm");

    cleanup (fixture);
  exception
    when others =>
      cleanup (fixture);
      raise;
  end repeated_processing_opportunities;

  procedure detached_direct_opportunity_preserves_session_boundary
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture    : Test_Fixture;
    dispatched : Boolean;
    status     : Clair.Status.Code;
  begin
    initialize_fixture (fixture);

    status := Guiyom.Event_Loop_Test_Support.unregister_or_fail_stop (fixture.event_source);
    require_ok (status, "Session Event Source removal failed");
    fixture.source_ready := False;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.runtime_lease_is_active_for_test
         (fixture.session),
       "detaching the loop adapter must not release the Runtime lease");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.control_ingress_is_open_for_test
         (fixture.session),
       "detaching the loop adapter must not close control ingress");

    Guiyom.Session.Tester.request_maintenance_wakeup_for_test (fixture.session);
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test
      (fixture.session);

    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Session.Tester.maintenance_wakeup_is_pending_for_test
         (fixture.session),
       "direct processing must consume the same Session maintenance work");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.runtime_lease_is_active_for_test
         (fixture.session),
       "direct processing must not alter the Runtime lease");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.control_ingress_is_open_for_test
         (fixture.session),
       "direct processing must not alter control ingress");

    fixture.source_ready := True; -- Cleanup obligation includes failed registration.
    status := Guiyom.Session.Event_Source.register
      (fixture.event_source,
       fixture.main_loop'unchecked_access,
       fixture.session'unchecked_access);
    require_ok (status, "Session Event Source re-registration failed");

    Guiyom.Session.Tester.request_maintenance_wakeup_for_test (fixture.session);
    status := Clair.Event_Loop.iterate (fixture.main_loop, 1_000, dispatched);
    require_ok (status, "Session Event Source iteration after rebind failed");
    Clair.Test.Assertions.assert_true
      (reporter, dispatched,
       "rebound loop adapter must provide another processing opportunity");
    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Session.Tester.maintenance_wakeup_is_pending_for_test
         (fixture.session),
       "rebound loop processing must consume pending maintenance");

    cleanup (fixture);
  exception
    when others =>
      cleanup (fixture);
      raise;
  end detached_direct_opportunity_preserves_session_boundary;

  procedure queued_opportunities_preserve_readiness
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    first, second : Guiyom.Events.Queue.Delivery_Id;
    dispatched : Boolean;
    status : Clair.Status.Code;
    event : constant Guiyom.Events.Event := (kind => Guiyom.Events.None, others => <>);
  begin
    initialize_fixture (fixture);
    Guiyom.Session.Tester.enqueue_delivered_event_for_test
      (fixture.session, event, first);
    Guiyom.Session.Tester.enqueue_delivered_event_for_test
      (fixture.session, event, second);
    status := Clair.Event_Loop.iterate (fixture.main_loop, 1_000, dispatched);
    require_ok (status, "first queued opportunity failed");
    Clair.Test.Assertions.assert_true
      (reporter, dispatched and then
       Guiyom.Session.Tester.event_delivery_completed_for_test (fixture.session, first)
       and then not Guiyom.Session.Tester.event_delivery_completed_for_test (fixture.session, second),
       "First queued opportunity completes exactly one FIFO delivery");
    status := Clair.Event_Loop.iterate (fixture.main_loop, 1_000, dispatched);
    require_ok (status, "second queued opportunity failed");
    Clair.Test.Assertions.assert_true
      (reporter, dispatched and then
       Guiyom.Session.Tester.event_delivery_completed_for_test (fixture.session, second),
       "Second queued delivery dispatches without another enqueue or signal");
    status := Clair.Event_Loop.iterate (fixture.main_loop, 1_000, dispatched);
    require_ok (status, "queued opportunity quiescence failed");
    Clair.Test.Assertions.assert_false
      (reporter, dispatched, "Completed FIFO does not self-signal");
    cleanup (fixture);
  exception
    when others => cleanup (fixture); raise;
  end queued_opportunities_preserve_readiness;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Queued opportunities preserve readiness",
       queued_opportunities_preserve_readiness'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Hidden modal snapshot survives publication failure",
       hidden_modal_snapshot_survives_publish_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Idle Session Event Source quiesces after startup work",
       idle_session_event_source_quiesces'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Blocked control publication does not self-spin Session source",
       blocked_control_publication_does_not_self_spin'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Snapshot recovery resumes only after consumer capacity return",
       snapshot_recovery_waits_for_consumer_capacity_return'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "Display replacement snapshot requires actual consumer progress",
       reconnect_snapshot_waits_for_real_capacity_return'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "Capacity-resume snapshot capture failure retains next opportunity",
       resumed_snapshot_capture_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Initial snapshot capture failure retains retry responsibility",
       initial_snapshot_capture_failure'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "Repeated snapshot capture failure is bounded and recoverable",
       repeated_snapshot_capture_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Snapshot retry excludes a retired Window",
       snapshot_retry_after_window_retirement'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Session shutdown cancels pending snapshot capture retry",
       snapshot_retry_cancelled_by_shutdown'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "Initial snapshot retry-owner startup failure stays explicit",
       snapshot_retry_owner_startup_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Resumed snapshot retry-owner startup failure stays explicit",
       snapshot_resume_owner_startup_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Snapshot contract failure is not a resource retry",
       snapshot_retry_contract_failure'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "Capacity-resume contract failure cancels an existing timer",
       snapshot_resume_contract_failure'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "System failure supersedes snapshot-only restoration",
       system_failure_supersedes_snapshot_retry'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Session Event Source dispatches repeated processing opportunities",
       repeated_processing_opportunities'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Detached direct processing preserves Session boundary state",
       detached_direct_opportunity_preserves_session_boundary'access);
  end run;

end Tests.Session_Event_Source;

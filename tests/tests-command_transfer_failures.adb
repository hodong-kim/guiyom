-- ============================================================================
-- tests-command_transfer_failures.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Clair.Test.Assertions;
with Guiyom.Display.Command_Execution;
with Guiyom.Display_Commands;
with Guiyom.Display_Commands.Channel;
with Guiyom.Display_Commands.Channel.Tester;
with Guiyom.Events;
with Clair.Status;
with Guiyom.Display_Commands.Channel.Transfer_Tester;
with Guiyom.Display.Resource_Pool.Tester;

package body Tests.Command_Transfer_Failures is

  use type Ada.Exceptions.Exception_Id;
  use type Clair.Status.Code;
  use type Guiyom.Display_Commands.Command_Access;
  use type Guiyom.Display_Commands.Kind;

  subtype Probe_Id is Positive range 1 .. 32;

  function make_probe (id : Probe_Id)
  return Guiyom.Display_Commands.Command_Access is
  begin
    return new Guiyom.Display_Commands.Command'
      (kind  => Guiyom.Display_Commands.Request_Focus,
       focus =>
         (handle    => Guiyom.NULL_WINDOW_HANDLE,
          timestamp => Long_Long_Integer(id)));
  end make_probe;

  function make_failing_command
  return Guiyom.Display_Commands.Command_Access is
  begin
    return new Guiyom.Display_Commands.Command'
      (kind         => Guiyom.Display_Commands.Apply_Window_Size_Control,
       size_control => (others => <>));
  end make_failing_command;

  function command_probe_id
    (command : Guiyom.Display_Commands.Command_Access) return Probe_Id is
  begin
    if command = null or else
       command.kind /= Guiyom.Display_Commands.Request_Focus
    then
      raise Program_Error with "Command transfer fixture acquired wrong kind";
    end if;
    return Probe_Id(command.focus.timestamp);
  end command_probe_id;

  type Channel_Fixture is limited record
    relay       : aliased Guiyom.Display_Commands.Channel.Relay;
    producer    : Guiyom.Display_Commands.Channel.Producer;
    consumer    : Guiyom.Display_Commands.Channel.Consumer;
    initialized : Boolean := False;
  end record;

  procedure initialize
    (fixture : in out Channel_Fixture;
     resume_queue : access Guiyom.Events.Queue.Context := null) is
  begin
    Guiyom.Display_Commands.Channel.initialize
      (fixture.relay'unchecked_access,
       fixture.producer,
       fixture.consumer, publication_resume_queue => resume_queue);
    fixture.initialized := True;
  end initialize;

  procedure finalize (fixture : in out Channel_Fixture) is
  begin
    if fixture.initialized then
      Guiyom.Display_Commands.Channel.finalize
        (fixture.relay'unchecked_access,
         fixture.producer,
         fixture.consumer);
      fixture.initialized := False;
    end if;
  end finalize;

  procedure release_command
    (command : in out Guiyom.Display_Commands.Command_Access) is
  begin
    if command /= null then
      Guiyom.Display_Commands.release (command);
    end if;
  end release_command;

  procedure stage_required
    (fixture : in out Channel_Fixture;
     command : in out Guiyom.Display_Commands.Command_Access)
  is
    success : Boolean;
  begin
    Guiyom.Display_Commands.Channel.put (fixture.producer, command, success);
    if not success or else command /= null then
      raise Program_Error with
        "Command transfer fixture could not transfer caller ownership";
    end if;
  end stage_required;

  procedure acquire_required
    (fixture : in out Channel_Fixture;
     command : out Guiyom.Display_Commands.Command_Access)
  is
    found : Boolean;
  begin
    Guiyom.Display_Commands.Channel.get (fixture.consumer, command, found);
    if not found or else command = null then
      raise Program_Error with
        "Command transfer fixture could not acquire channel ownership";
    end if;
  end acquire_required;

  procedure complete_probe
    (command : in out Guiyom.Display_Commands.Command_Access;
     backend : in out Guiyom.Display.Resource_Pool.Tester.Context;
     expected_id : Probe_Id)
  is
    failed : Boolean;
    error  : Ada.Exceptions.Exception_Occurrence;
  begin
    if command_probe_id (command) /= expected_id then
      raise Program_Error with "Command transfer fixture reordered a command";
    end if;

    Guiyom.Display.Command_Execution.execute_and_release
      (command, backend, failed, error);
    if failed or else command /= null then
      raise Program_Error with
        "Command transfer fixture failed to consume normal ownership";
    end if;
  end complete_probe;

  procedure assert_channel_empty
    (reporter : in out Clair.Test.Reporter.Context;
     fixture  : Channel_Fixture;
     message  : String) is
  begin
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display_Commands.Channel.Transfer_Tester.staged_command_count
         (fixture.producer),
       0,
       message & " staged command count");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display_Commands.Channel.Transfer_Tester.ready_command_count
         (fixture.producer),
       0,
       message & " ready command count");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display_Commands.Channel.Transfer_Tester.active_command_count
         (fixture.consumer),
       0,
       message & " active command count");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display_Commands.Channel.Transfer_Tester.token_accounting_is_valid
         (fixture.producer, fixture.consumer),
       message & " token accounting");
  end assert_channel_empty;

  procedure test_successful_transfer_clears_source_access
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture   : Channel_Fixture;
    backend   : Guiyom.Display.Resource_Pool.Tester.Context;
    command   : Guiyom.Display_Commands.Command_Access := null;
    success   : Boolean;
    published : Boolean;

    procedure cleanup is
    begin
      release_command (command);
      finalize (fixture);
    end cleanup;
  begin
    initialize (fixture);

    command := make_probe (1);
    Guiyom.Display_Commands.Channel.put (fixture.producer, command, success);
    Clair.Test.Assertions.assert_true
      (reporter, success and then command = null,
       "Successful staging must transfer and clear caller ownership.");

    Guiyom.Display_Commands.Channel.publish (fixture.producer);
    acquire_required (fixture, command);
    complete_probe (command, backend, 1);

    command := make_probe (2);
    published := Guiyom.Display_Commands.Channel.try_publish
      (fixture.producer, command);
    Clair.Test.Assertions.assert_true
      (reporter, published and then command = null,
       "Successful direct publication must clear caller ownership.");

    acquire_required (fixture, command);
    complete_probe (command, backend, 2);
    assert_channel_empty
      (reporter, fixture,
       "Successful transfers must leave one unambiguous owner.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_successful_transfer_clears_source_access;

  procedure test_acquired_execution_failure_releases_once
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Channel_Fixture;
    backend : Guiyom.Display.Resource_Pool.Tester.Context;
    command : Guiyom.Display_Commands.Command_Access := null;
    failed  : Boolean;
    error   : Ada.Exceptions.Exception_Occurrence;

    procedure cleanup is
    begin
      release_command (command);
      finalize (fixture);
    end cleanup;
  begin
    initialize (fixture);

    command := make_failing_command;
    stage_required (fixture, command);
    Guiyom.Display_Commands.Channel.publish (fixture.producer);
    acquire_required (fixture, command);

    Guiyom.Display.Command_Execution.execute_and_release
      (command, backend, failed, error);

    Clair.Test.Assertions.assert_true
      (reporter, failed,
       "An invalid acquired command must report execution failure.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Ada.Exceptions.exception_identity (error) = Program_Error'identity,
       "Execution completion must preserve the validation failure identity.");
    Clair.Test.Assertions.assert_true
      (reporter, command = null,
       "Execution failure must still consume acquired command ownership.");

    command := make_probe (2);
    stage_required (fixture, command);
    Guiyom.Display_Commands.Channel.publish (fixture.producer);
    acquire_required (fixture, command);
    complete_probe (command, backend, 2);
    assert_channel_empty
      (reporter, fixture,
       "Execution failure must leave no ambiguous command owner.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_acquired_execution_failure_releases_once;

  procedure test_transfer_before_failure_retains_producer_ownership
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Channel_Fixture;
    backend : Guiyom.Display.Resource_Pool.Tester.Context;
    command : Guiyom.Display_Commands.Command_Access := null;
    success : Boolean;
    notified : Boolean;
    notification_count : Natural;

    procedure cleanup is
    begin
      release_command (command);
      finalize (fixture);
    end cleanup;
  begin
    initialize (fixture);

    command := make_probe (1);
    stage_required (fixture, command);
    command := make_probe (2);
    stage_required (fixture, command);
    Guiyom.Display_Commands.Channel.publish (fixture.producer);
    Guiyom.Display_Commands.Channel.Transfer_Tester.drain_notifications
      (fixture.consumer, notification_count);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, notification_count, 1,
       "Initial transfer must emit one notification unit.");

    acquire_required (fixture, command);
    complete_probe (command, backend, 1);

    command := make_probe (3);
    stage_required (fixture, command);
    Guiyom.Display_Commands.Channel.publish (fixture.producer);
    Guiyom.Display_Commands.Channel.Transfer_Tester.drain_notifications
      (fixture.consumer, notification_count);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, notification_count, 1,
       "Second transfer must emit one notification unit.");

    command := make_probe (4);
    stage_required (fixture, command);
    Guiyom.Display_Commands.Channel.Transfer_Tester.fill_staging_to_capacity
      (fixture.producer);

    command := make_probe (5);
    Guiyom.Display_Commands.Channel.put (fixture.producer, command, success);
    Clair.Test.Assertions.assert_false
      (reporter, success,
       "A full staged buffer with no transferable token must reject ingress.");
    Clair.Test.Assertions.assert_true
      (reporter, command /= null and then command_probe_id (command) = 5,
       "Rejected ingress must retain caller ownership.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display_Commands.Channel.Transfer_Tester.staged_command_count
         (fixture.producer),
       Guiyom.Display_Commands.Channel.MAX_COMMANDS_PER_BUFFER,
       "Pre-transfer rejection must preserve staged ownership.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display_Commands.Channel.Transfer_Tester.ready_command_count
         (fixture.producer),
       1,
       "Pre-transfer rejection must preserve ready ownership.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display_Commands.Channel.Transfer_Tester.active_command_count
         (fixture.consumer),
       1,
       "Pre-transfer rejection must preserve active ownership.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display_Commands.Channel.Transfer_Tester.token_accounting_is_valid
         (fixture.producer, fixture.consumer),
       "Pre-transfer rejection must preserve all three token owners.");

    Guiyom.Display_Commands.Channel.Transfer_Tester.try_read_notification
      (fixture.consumer, notified);
    Clair.Test.Assertions.assert_false
      (reporter, notified,
       "Pre-transfer rejection must not emit a notification.");
    release_command (command);

    Guiyom.Display_Commands.Channel.Transfer_Tester.restore_staging_count
      (fixture.producer, 1);

    acquire_required (fixture, command);
    complete_probe (command, backend, 2);
    acquire_required (fixture, command);
    complete_probe (command, backend, 3);
    Guiyom.Display_Commands.Channel.publish (fixture.producer);
    acquire_required (fixture, command);
    complete_probe (command, backend, 4);

    command := make_probe (6);
    stage_required (fixture, command);
    Guiyom.Display_Commands.Channel.publish (fixture.producer);
    acquire_required (fixture, command);
    complete_probe (command, backend, 6);

    Guiyom.Display_Commands.Channel.Transfer_Tester.drain_notifications
      (fixture.consumer, notification_count);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, notification_count, 1,
       "Recovered transfers may coalesce into one wakeup consumption.");
    assert_channel_empty
      (reporter, fixture,
       "Pre-transfer failure recovery must restore channel baseline.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_transfer_before_failure_retains_producer_ownership;

  procedure test_transfer_after_failure_preserves_ready_command
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture  : Channel_Fixture;
    backend  : Guiyom.Display.Resource_Pool.Tester.Context;
    command  : Guiyom.Display_Commands.Command_Access := null;
    raised   : Boolean := False;
    found    : Boolean;
    notified : Boolean;

    procedure cleanup is
    begin
      release_command (command);
      finalize (fixture);
    end cleanup;
  begin
    initialize (fixture);
    command := make_probe (1);
    stage_required (fixture, command);

    begin
      Guiyom.Display_Commands.Channel.Transfer_Tester
        .transfer_then_raise_before_notification (fixture.producer);
    exception
      when Guiyom.Display_Commands.Channel.Transfer_Tester
        .Transfer_After_Publication =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter, raised,
       "Injected post-transfer fault must occur after ready publication.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display_Commands.Channel.Transfer_Tester.staged_command_count
         (fixture.producer), 0,
       "Transferred ownership must clear producer staging.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display_Commands.Channel.Transfer_Tester.ready_command_count
         (fixture.producer), 1,
       "Post-transfer fault must preserve ready ownership.");
    Guiyom.Display_Commands.Channel.Transfer_Tester.try_read_notification
      (fixture.consumer, notified);
    Clair.Test.Assertions.assert_false
      (reporter, notified,
       "Injected post-transfer fault must precede notification.");

    acquire_required (fixture, command);
    complete_probe (command, backend, 1);
    Guiyom.Display_Commands.Channel.get (fixture.consumer, command, found);
    Clair.Test.Assertions.assert_false
      (reporter, found,
       "Transferred command must be acquired exactly once.");

    command := make_probe (2);
    stage_required (fixture, command);
    Guiyom.Display_Commands.Channel.publish (fixture.producer);
    Guiyom.Display_Commands.Channel.Transfer_Tester.try_read_notification
      (fixture.consumer, notified);
    Clair.Test.Assertions.assert_true
      (reporter, notified,
       "A later normal transfer must still notify the consumer.");
    acquire_required (fixture, command);
    complete_probe (command, backend, 2);
    assert_channel_empty
      (reporter, fixture,
       "Post-transfer failure recovery must restore channel baseline.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_transfer_after_failure_preserves_ready_command;

  procedure test_preexisting_notification_coalesces_with_transfer
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture  : Channel_Fixture;
    backend  : Guiyom.Display.Resource_Pool.Tester.Context;
    command  : Guiyom.Display_Commands.Command_Access := null;
    notified : Boolean;

    procedure cleanup is
    begin
      release_command (command);
      finalize (fixture);
    end cleanup;
  begin
    initialize (fixture);
    Guiyom.Display_Commands.Channel.Transfer_Tester.prime_notification
      (fixture.producer);

    command := make_probe (1);
    stage_required (fixture, command);
    Guiyom.Display_Commands.Channel.publish (fixture.producer);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display_Commands.Channel.Transfer_Tester.ready_command_count
         (fixture.producer), 1,
       "A preexisting notification must not prevent transfer.");
    acquire_required (fixture, command);
    complete_probe (command, backend, 1);

    Guiyom.Display_Commands.Channel.Transfer_Tester.try_read_notification
      (fixture.consumer, notified);
    Clair.Test.Assertions.assert_true
      (reporter, notified,
       "Coalesced notification must remain consumable.");
    Guiyom.Display_Commands.Channel.Transfer_Tester.try_read_notification
      (fixture.consumer, notified);
    Clair.Test.Assertions.assert_false
      (reporter, notified,
       "Consuming coalesced notification must restore baseline.");

    command := make_probe (2);
    stage_required (fixture, command);
    Guiyom.Display_Commands.Channel.publish (fixture.producer);
    Guiyom.Display_Commands.Channel.Transfer_Tester.try_read_notification
      (fixture.consumer, notified);
    Clair.Test.Assertions.assert_true
      (reporter, notified,
       "Following command must still notify normally.");
    acquire_required (fixture, command);
    complete_probe (command, backend, 2);
    assert_channel_empty
      (reporter, fixture,
       "Notification coalescing must restore channel baseline.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_preexisting_notification_coalesces_with_transfer;

  procedure test_notification_failure_recovers_by_polling
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture  : Channel_Fixture;
    backend  : Guiyom.Display.Resource_Pool.Tester.Context;
    command  : Guiyom.Display_Commands.Command_Access := null;
    notified : Boolean;

    procedure cleanup is
    begin
      release_command (command);
      finalize (fixture);
    end cleanup;
  begin
    initialize (fixture);
    command := make_probe (1);
    stage_required (fixture, command);
    Guiyom.Display_Commands.Channel.Transfer_Tester
      .fail_next_notification_signal (fixture.producer);
    Guiyom.Display_Commands.Channel.publish (fixture.producer);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display_Commands.Channel.Transfer_Tester.ready_command_count
         (fixture.producer), 1,
       "Notification failure must preserve ready ownership.");
    acquire_required (fixture, command);
    complete_probe (command, backend, 1);

    finalize (fixture);
    initialize (fixture);
    command := make_probe (2);
    stage_required (fixture, command);
    Guiyom.Display_Commands.Channel.publish (fixture.producer);
    Guiyom.Display_Commands.Channel.Transfer_Tester.try_read_notification
      (fixture.consumer, notified);
    Clair.Test.Assertions.assert_true
      (reporter, notified,
       "Channel reinitialization must restore notification delivery.");
    acquire_required (fixture, command);
    complete_probe (command, backend, 2);
    assert_channel_empty
      (reporter, fixture,
       "Notification failure recovery must leave balanced ownership.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_notification_failure_recovers_by_polling;

  procedure test_delayed_notification_after_poll_does_not_duplicate
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture  : Channel_Fixture;
    backend  : Guiyom.Display.Resource_Pool.Tester.Context;
    command  : Guiyom.Display_Commands.Command_Access := null;
    found    : Boolean;
    notified : Boolean;

    procedure cleanup is
    begin
      release_command (command);
      finalize (fixture);
    end cleanup;
  begin
    initialize (fixture);
    command := make_probe (1);
    stage_required (fixture, command);
    Guiyom.Display_Commands.Channel.publish (fixture.producer);
    acquire_required (fixture, command);
    complete_probe (command, backend, 1);

    Guiyom.Display_Commands.Channel.Transfer_Tester.try_read_notification
      (fixture.consumer, notified);
    Clair.Test.Assertions.assert_true
      (reporter, notified,
       "Delayed notification must remain pending after polling.");
    Guiyom.Display_Commands.Channel.get (fixture.consumer, command, found);
    Clair.Test.Assertions.assert_false
      (reporter, found,
       "Delayed notification processing must observe empty channel.");

    command := make_probe (2);
    stage_required (fixture, command);
    Guiyom.Display_Commands.Channel.publish (fixture.producer);
    Guiyom.Display_Commands.Channel.Transfer_Tester.try_read_notification
      (fixture.consumer, notified);
    Clair.Test.Assertions.assert_true
      (reporter, notified,
       "Next command must still provide a notification.");
    acquire_required (fixture, command);
    complete_probe (command, backend, 2);
    assert_channel_empty
      (reporter, fixture,
       "Polling and delayed notification must leave balanced accounting.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_delayed_notification_after_poll_does_not_duplicate;

  procedure test_finalize_cleans_each_owned_state
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture  : Channel_Fixture;
    backend  : Guiyom.Display.Resource_Pool.Tester.Context;
    command  : Guiyom.Display_Commands.Command_Access := null;
    notified : Boolean;

    procedure cleanup is
    begin
      finalize (fixture);
      release_command (command);
    end cleanup;
  begin
    initialize (fixture);

    command := make_probe (1);
    stage_required (fixture, command);
    finalize (fixture);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display_Commands.Channel.Transfer_Tester.staged_command_count
         (fixture.producer), 0,
       "Finalize must clear staged ownership state.");

    initialize (fixture);
    command := make_probe (2);
    stage_required (fixture, command);
    Guiyom.Display_Commands.Channel.publish (fixture.producer);
    finalize (fixture);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display_Commands.Channel.Transfer_Tester.ready_command_count
         (fixture.producer), 0,
       "Finalize must clear transferred ready state.");

    initialize (fixture);
    command := make_probe (3);
    stage_required (fixture, command);
    command := make_probe (4);
    stage_required (fixture, command);
    Guiyom.Display_Commands.Channel.publish (fixture.producer);
    acquire_required (fixture, command);
    Clair.Test.Assertions.assert_true
      (reporter, command_probe_id (command) = 3,
       "Consumer must own the acquired command before channel finalize.");
    finalize (fixture);
    Clair.Test.Assertions.assert_true
      (reporter, command /= null and then command_probe_id (command) = 3,
       "Channel finalize must not consume caller-held acquired ownership.");
    release_command (command);

    initialize (fixture);
    command := make_probe (5);
    stage_required (fixture, command);
    Guiyom.Display_Commands.Channel.publish (fixture.producer);
    Guiyom.Display_Commands.Channel.Transfer_Tester.try_read_notification
      (fixture.consumer, notified);
    Clair.Test.Assertions.assert_true
      (reporter, notified,
       "Reinitialized channel must notify normally.");
    acquire_required (fixture, command);
    complete_probe (command, backend, 5);
    assert_channel_empty
      (reporter, fixture,
       "Repeated finalize/reinitialize must restore baseline accounting.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_finalize_cleans_each_owned_state;

  procedure test_high_count_transfer_and_replacement_remain_bounded
    (reporter : in out Clair.Test.Reporter.Context)
  is
    NORMAL_TRANSITIONS : constant Positive := 100_000;
    REPLACEMENT_CYCLES : constant Positive := 1_000;
    fixture             : Channel_Fixture;
    command             : Guiyom.Display_Commands.Command_Access := null;
    success             : Boolean := False;
    found               : Boolean := False;
    published           : Boolean := False;
    notified            : Boolean := False;
    normal_ok           : Boolean := True;
    replacement_ok      : Boolean := True;
    normal_completed    : Natural := 0;
    replacement_completed : Natural := 0;
    notification_count  : Natural := 0;

    procedure cleanup is
    begin
      release_command (command);
      finalize (fixture);
    end cleanup;
  begin
    initialize (fixture);

    for index in 1 .. NORMAL_TRANSITIONS loop
      declare
        expected_id : constant Probe_Id :=
          Probe_Id(((index - 1) mod Probe_Id'last) + 1);
      begin
        command := make_probe (expected_id);
        Guiyom.Display_Commands.Channel.put
          (fixture.producer, command, success);
        if not success or else command /= null then
          normal_ok := False;
          exit;
        end if;

        Guiyom.Display_Commands.Channel.publish (fixture.producer);
        Guiyom.Display_Commands.Channel.Transfer_Tester.try_read_notification
          (fixture.consumer, notified);
        if not notified then
          normal_ok := False;
          exit;
        end if;

        Guiyom.Display_Commands.Channel.get
          (fixture.consumer, command, found);
        if not found or else command = null or else
           command_probe_id (command) /= expected_id
        then
          normal_ok := False;
          exit;
        end if;

        release_command (command);
        normal_completed := normal_completed + 1;
      end;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       normal_ok and then normal_completed = NORMAL_TRANSITIONS,
       "100,000 normal DCTR publish/consume transitions must preserve ordered " &
       "single ownership.");
    if not normal_ok then
      cleanup;
      return;
    end if;

    assert_channel_empty
      (reporter, fixture,
       "High-count normal transfer must restore bounded token accounting.");

    for cycle in 1 .. REPLACEMENT_CYCLES loop
      pragma unreferenced (cycle);

      command := make_probe (1);
      stage_required (fixture, command);
      Guiyom.Display_Commands.Channel.Transfer_Tester.fill_staging_to_capacity
        (fixture.producer);
      Guiyom.Display_Commands.Channel.publish (fixture.producer);

      command := new Guiyom.Display_Commands.Command'
        (kind            => Guiyom.Display_Commands.Snapshot_Recovery,
         system_snapshot => (others => <>));
      published := Guiyom.Display_Commands.Channel.try_publish
        (fixture.producer, command);
      if not published or else command /= null then
        replacement_ok := False;
        exit;
      end if;

      Guiyom.Display_Commands.Channel.Transfer_Tester.drain_notifications
        (fixture.consumer, notification_count);
      if notification_count /= 1 then
        replacement_ok := False;
        exit;
      end if;

      Guiyom.Display_Commands.Channel.get
        (fixture.consumer, command, found);
      if not found or else command = null or else
         command.kind /= Guiyom.Display_Commands.Snapshot_Recovery or else
         not Guiyom.Display_Commands.Channel.Transfer_Tester
           .token_accounting_is_valid (fixture.producer, fixture.consumer)
      then
        replacement_ok := False;
        exit;
      end if;

      release_command (command);
      replacement_completed := replacement_completed + 1;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       replacement_ok and then replacement_completed = REPLACEMENT_CYCLES,
       "Repeated full-buffer snapshot replacement must remain bounded " &
       "without command duplication or token-accounting debt.");
    assert_channel_empty
      (reporter, fixture,
       "Repeated snapshot replacement must restore bounded token accounting.");

    cleanup;
  exception
    when others => cleanup; raise;
  end test_high_count_transfer_and_replacement_remain_bounded;

  procedure test_snapshot_replaces_ready_with_unread_active
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Channel renames Guiyom.Display_Commands.Channel;
    package Observation renames Channel.Transfer_Tester;
    C : constant Positive := Channel.MAX_COMMANDS_PER_BUFFER;
    pragma Compile_Time_Error(C < 2, "Unread active batch requires capacity >= 2");
    -- Nonowning identities only; clear each before releasing the real owner.
    identities : array (1 .. C) of Guiyom.Display_Commands.Command_Access :=
      [others => null];
    fixture : Channel_Fixture;
    command : Guiyom.Display_Commands.Command_Access := null;
    snapshot_identity : Guiyom.Display_Commands.Command_Access := null;
    published, found : Boolean;
    ordered : Boolean := True;

    procedure cleanup is
    begin
      release_command (command);
      finalize (fixture);
    end cleanup;

    procedure assert_ledger (staged, ready, active : Natural) is
      state : constant Observation.Control_Pressure_Observation :=
        Observation.observe_control_pressure
          (fixture.producer, fixture.consumer);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         state.valid and then state.staged = staged and then
         state.ready = ready and then state.active = active,
         "Stable original endpoints conserve all three DCTR tokens.");
    end assert_ledger;

    function active_id (index : Positive) return Probe_Id is
      (Probe_Id(((index - 1) mod 30) + 1));
  begin
    initialize (fixture);
    -- Real commands and the original unit-owned Consumer only: no fabricated
    -- token/count state and no second endpoint. One get leaves an unread batch.
    for index in 1 .. C loop
      command := make_probe (active_id(index));
      identities(index) := command;
      stage_required (fixture, command);
    end loop;
    acquire_required (fixture, command);
    ordered := command = identities(1) and then
      command_probe_id(command) = active_id(1);
    identities(1) := null;
    release_command (command);
    assert_ledger (0, 0, C - 1);

    for index in 1 .. C loop
      command := make_probe (31);
      stage_required (fixture, command);
    end loop;
    assert_ledger (0, C, C - 1);
    for index in 1 .. C loop
      command := make_probe (32);
      stage_required (fixture, command);
    end loop;
    assert_ledger (C, C, C - 1);

    -- Ordinary publication cannot replace ready. Snapshot publication can,
    -- reusing staging even though no fourth buffer/token is available.
    Channel.publish (fixture.producer);
    assert_ledger (C, C, C - 1);
    command := new Guiyom.Display_Commands.Command'
      (kind => Guiyom.Display_Commands.Snapshot_Recovery,
       system_snapshot => (others => <>));
    snapshot_identity := command;
    published := Channel.try_publish (fixture.producer, command);
    Clair.Test.Assertions.assert_true
      (reporter, published and then command = null,
       "Stable active/ready/staging saturation does not refuse a snapshot.");
    if not published then
      cleanup;
      return;
    end if;
    assert_ledger (0, 1, C - 1);

    for index in 2 .. C loop
      acquire_required (fixture, command);
      ordered := ordered and then command = identities(index) and then
        command_probe_id(command) = active_id(index);
      identities(index) := null;
      release_command (command);
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, ordered,
       "Snapshot replacement preserves the unread active batch in order.");
    assert_ledger (0, 1, 0);
    acquire_required (fixture, command);
    Clair.Test.Assertions.assert_true
      (reporter, command = snapshot_identity and then
       command.kind = Guiyom.Display_Commands.Snapshot_Recovery,
       "Only the exact replacement snapshot follows the active batch.");
    snapshot_identity := null;
    release_command (command);
    Channel.get (fixture.consumer, command, found);
    Clair.Test.Assertions.assert_true
      (reporter, not found and then command = null,
       "Superseded ready/staging commands and snapshot are not delivered again.");
    assert_channel_empty
      (reporter, fixture, "Active snapshot replacement restores token accounting.");

    -- A following ordinary publication remains usable after all three roles.
    command := make_probe (1);
    stage_required (fixture, command);
    Channel.publish (fixture.producer);
    acquire_required (fixture, command);
    Clair.Test.Assertions.assert_true
      (reporter, command_probe_id(command) = 1,
       "Ordinary ownership transfer resumes after saturated replacement.");
    release_command (command);
    assert_channel_empty
      (reporter, fixture, "Following publication leaves no command debt.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_snapshot_replaces_ready_with_unread_active;

  procedure test_empty_publish_preserves_snapshot_resume
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Channel renames Guiyom.Display_Commands.Channel;
    fixture : Channel_Fixture;
    queue : aliased Guiyom.Events.Queue.Context;
    queue_initialized : Boolean := False;
    command, snapshot : Guiyom.Display_Commands.Command_Access := null;
    published, resumed : Boolean;
    status : Clair.Status.Code;

    procedure cleanup is
    begin
      release_command (command);
      release_command (snapshot);
      finalize (fixture);
      if queue_initialized then
        status := Guiyom.Events.Queue.finalize (queue);
        queue_initialized := False;
        if status /= Clair.Status.OK then
          raise Program_Error with "Snapshot resume queue cleanup failed";
        end if;
      end if;
    end cleanup;
  begin
    status := Guiyom.Events.Queue.initialize (queue, capacity => 2);
    if status /= Clair.Status.OK then
      raise Program_Error with "Snapshot resume queue initialization failed";
    end if;
    queue_initialized := True;
    initialize (fixture, queue'unchecked_access);
    command := make_probe (1);
    stage_required (fixture, command);
    Channel.publish (fixture.producer);
    snapshot := new Guiyom.Display_Commands.Command'
      (kind => Guiyom.Display_Commands.Snapshot_Recovery,
       system_snapshot => (others => <>));
    Channel.Tester.fail_next_try_publish (fixture.relay);
    published := Channel.try_publish (fixture.producer, snapshot);
    Clair.Test.Assertions.assert_true
      (reporter, not published and then snapshot /= null,
       "Refused snapshot remains owned by its caller.");
    -- A normal empty flush has no ordinary obligation to retain or cancel.
    -- It must not erase a separately failed snapshot's capacity-return request.
    Channel.publish (fixture.producer);
    acquire_required (fixture, command);
    release_command (command);
    resumed := Channel.consume_publication_resume (fixture.producer);
    Clair.Test.Assertions.assert_true
      (reporter, resumed,
       "Empty ordinary publication must preserve failed snapshot resume.");
    Clair.Test.Assertions.assert_true
      (reporter, not Channel.consume_publication_resume (fixture.producer),
       "The original consumer capacity edge is consumed exactly once.");
    published := Channel.try_publish (fixture.producer, snapshot);
    Clair.Test.Assertions.assert_true
      (reporter, published and then snapshot = null,
       "The retained snapshot transfers on its next publication.");
    acquire_required (fixture, command);
    release_command (command);
    Clair.Test.Assertions.assert_true
      (reporter, not Channel.consume_publication_resume (fixture.producer),
       "Successful snapshot publication leaves no new retry request.");
    assert_channel_empty
      (reporter, fixture, "Snapshot resume preserves the original token ledger.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_empty_publish_preserves_snapshot_resume;

  procedure test_failed_resume_notification_preserves_edge
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Channel renames Guiyom.Display_Commands.Channel;
    fixture : Channel_Fixture;
    queue : aliased Guiyom.Events.Queue.Context;
    queue_initialized : Boolean := False;
    command, snapshot : Guiyom.Display_Commands.Command_Access := null;
    published, found : Boolean;
    status : Clair.Status.Code;

    procedure cleanup is
    begin
      release_command (command);
      release_command (snapshot);
      finalize (fixture);
      if queue_initialized then
        status := Guiyom.Events.Queue.finalize (queue);
        queue_initialized := False;
        if status /= Clair.Status.OK then
          raise Program_Error with "Resume notification queue cleanup failed";
        end if;
      end if;
    end cleanup;
  begin
    for consumed_before_retry in Boolean loop
      status := Guiyom.Events.Queue.initialize (queue, capacity => 2);
      if status /= Clair.Status.OK then
        raise Program_Error with "Resume notification queue initialization failed";
      end if;
      queue_initialized := True;
      initialize (fixture, queue'unchecked_access);
      -- Two original commands leave an unread active batch after the first get.
      for id in 1 .. 2 loop
        command := make_probe (id);
        stage_required (fixture, command);
      end loop;
      Channel.publish (fixture.producer);
      snapshot := new Guiyom.Display_Commands.Command'
        (kind => Guiyom.Display_Commands.Snapshot_Recovery,
         system_snapshot => (others => <>));
      Channel.Tester.fail_next_try_publish (fixture.relay);
      published := Channel.try_publish (fixture.producer, snapshot);
      Clair.Test.Assertions.assert_true
        (reporter, not published and then snapshot /= null,
         "Notification fixture retains the refused snapshot.");
      Channel.Tester.fail_next_resume_signal (fixture.relay);
      acquire_required (fixture, command);
      release_command (command);
      Clair.Test.Assertions.assert_true
        (reporter,
         Channel.Transfer_Tester.publication_resume_is_ready (fixture.producer)
         and then Channel.Tester.resume_notification_is_pending(fixture.consumer),
         "Failed notification retains an existing edge and consumer-local debt.");
      -- Neither ordinary publication nor successful snapshot replacement owns
      -- cancellation of that already transferred edge's failed notification.
      Channel.publish (fixture.producer);
      published := Channel.try_publish (fixture.producer, snapshot);
      Clair.Test.Assertions.assert_true
        (reporter, published and then snapshot = null and then
         Channel.Tester.resume_notification_is_pending(fixture.consumer),
         "Snapshot success preserves notification debt for the earlier edge.");
      if consumed_before_retry then
        Clair.Test.Assertions.assert_true
          (reporter, Channel.consume_publication_resume(fixture.producer),
           "Another Session opportunity can consume the edge before notification.");
      end if;
      acquire_required (fixture, command);
      release_command (command);
      Clair.Test.Assertions.assert_true
        (reporter,
         not Channel.Tester.resume_notification_is_pending(fixture.consumer),
         "Next original consumer opportunity settles notification-only debt.");
      Clair.Test.Assertions.assert_true
        (reporter, Channel.consume_publication_resume(fixture.producer) =
           not consumed_before_retry,
         "Notification retry cannot recreate a consumed capacity edge.");
      Clair.Test.Assertions.assert_true
        (reporter, not Channel.consume_publication_resume(fixture.producer),
         "Notification settlement leaves no duplicate edge.");
      acquire_required (fixture, command);
      release_command (command);
      Channel.get (fixture.consumer, command, found);
      Clair.Test.Assertions.assert_true
        (reporter, not found and then
         not Channel.consume_publication_resume(fixture.producer),
         "Later unrequested consumer progress cannot fabricate readiness.");
      assert_channel_empty
        (reporter, fixture, "Notification settlement restores the token ledger.");
      cleanup;
    end loop;

    -- Teardown must also settle debts that have not reached either retry path.
    status := Guiyom.Events.Queue.initialize (queue, capacity => 2);
    if status /= Clair.Status.OK then
      raise Program_Error with "Pending resume queue initialization failed";
    end if;
    queue_initialized := True;
    initialize (fixture, queue'unchecked_access);
    command := make_probe (1);
    stage_required (fixture, command);
    Channel.publish (fixture.producer);
    snapshot := new Guiyom.Display_Commands.Command'
      (kind => Guiyom.Display_Commands.Snapshot_Recovery,
       system_snapshot => (others => <>));
    Channel.Tester.fail_next_try_publish (fixture.relay);
    published := Channel.try_publish (fixture.producer, snapshot);
    Clair.Test.Assertions.assert_true
      (reporter, not published, "Pending cleanup starts with a refused snapshot.");
    Channel.Tester.fail_next_resume_signal (fixture.relay);
    acquire_required (fixture, command);
    release_command (command);
    Channel.Tester.fail_next_try_publish (fixture.relay);
    published := Channel.try_publish (fixture.producer, snapshot);
    Clair.Test.Assertions.assert_true
      (reporter, not published and then snapshot /= null and then
       Channel.Transfer_Tester.publication_resume_is_ready(fixture.producer)
       and then Channel.Tester.resume_notification_is_pending(fixture.consumer),
       "Cleanup starts with snapshot request, ready edge and notification debt.");
    cleanup;
    Clair.Test.Assertions.assert_true
      (reporter, Channel.Transfer_Tester.finalized_storage_is_empty
         (fixture.relay, fixture.producer, fixture.consumer),
       "Finalization clears both request owners and notification debt.");
    status := Guiyom.Events.Queue.initialize (queue, capacity => 2);
    if status /= Clair.Status.OK then
      raise Program_Error with "Reinitialized resume queue initialization failed";
    end if;
    queue_initialized := True;
    initialize (fixture, queue'unchecked_access);
    Channel.get (fixture.consumer, command, found);
    Clair.Test.Assertions.assert_true
      (reporter, not found and then
       not Channel.consume_publication_resume(fixture.producer) and then
       not Channel.Tester.resume_notification_is_pending(fixture.consumer),
       "Reinitialization cannot inherit a stale request, edge or notification.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_failed_resume_notification_preserves_edge;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Successful transfer clears caller ownership",
       test_successful_transfer_clears_source_access'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Acquired execution failure releases exactly once",
       test_acquired_execution_failure_releases_once'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Transfer-before failure retains producer ownership",
       test_transfer_before_failure_retains_producer_ownership'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Transfer-after failure preserves ready command",
       test_transfer_after_failure_preserves_ready_command'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Preexisting notification coalesces with transfer",
       test_preexisting_notification_coalesces_with_transfer'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Notification failure recovers by polling",
       test_notification_failure_recovers_by_polling'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Delayed notification after polling does not duplicate",
       test_delayed_notification_after_poll_does_not_duplicate'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Finalize cleans staged transferred and acquired states",
       test_finalize_cleans_each_owned_state'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "High-count transfer and snapshot replacement remain bounded",
       test_high_count_transfer_and_replacement_remain_bounded'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Snapshot replaces ready while original consumer retains active batch",
       test_snapshot_replaces_ready_with_unread_active'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Empty ordinary publication preserves failed snapshot resume",
       test_empty_publish_preserves_snapshot_resume'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Failed resume notification preserves only the existing edge",
       test_failed_resume_notification_preserves_edge'access);
  end run;

end Tests.Command_Transfer_Failures;

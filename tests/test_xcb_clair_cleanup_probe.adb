-- FreeBSD-only XCB/Clair native cleanup failure acceptance probe.
-- Each mode is an isolated native-failure process. Factory quarantine uses
-- _exit rather than consuming storage after unknown native release.
with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Text_IO;
with Clair.Status;
with Guiyom.Display;
with Guiyom.Display_Factory;
with Guiyom.Display_Provider;
with Guiyom.Display_Channels;
with Guiyom.Display.Channel_Binding;
with Guiyom.Display_Commands.Channel;
with Guiyom.Display.XCB;
with Guiyom.Display.XCB.Tester;
with Guiyom.Events;
with Interfaces.C;

procedure Test_XCB_Clair_Cleanup_Probe is
  use type Clair.Status.Code;
  use type Guiyom.Display_Factory.Instance_Access;
  use type Guiyom.Display_Factory.Factory_Access;
  use type Guiyom.Display_Factory.Release_Preparation_Outcome;
  use type Interfaces.C.int;

  procedure arm (fd : Interfaces.C.int; count : Interfaces.C.int)
  with Import, Convention => C,
       External_Name => "guiyom_xcb_cleanup_probe_arm";
  function failures return Interfaces.C.int
  with Import, Convention => C,
       External_Name => "guiyom_xcb_cleanup_probe_failures";
  function successes return Interfaces.C.int
  with Import, Convention => C,
       External_Name => "guiyom_xcb_cleanup_probe_successes";
  procedure emergency_exit (code : Interfaces.C.int)
  with Import, Convention => C, No_Return,
       External_Name => "_exit";

  shared : aliased Guiyom.Display_Commands.Channel.Relay;
  producer : aliased Guiyom.Display_Commands.Channel.Producer;
  consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
  events : aliased Guiyom.Events.Queue.Context;
  channels : aliased Guiyom.Display_Channels.Bundle :=
    (control_consumer => consumer'unchecked_access,
     event_queue => events'unchecked_access, ordinary_presentation => null);
  display : Guiyom.Display.XCB.Context;
  mode : constant String :=
    (if Ada.Command_Line.Argument_Count = 1 then
       Ada.Command_Line.Argument (1) else "");
  persistent : constant Boolean :=
    mode = "--persistent" or else
    mode = "--fatal" or else
    mode = "--startup";
  startup_failed : Boolean := False;
  failure_budget : constant Interfaces.C.int := (if persistent then 3 else 1);
  complete : Boolean := False;
  refused : Boolean := False;
  factory_mode : constant Boolean := mode = "--factory";

  procedure require (condition : Boolean; description : String) is
  begin
    if not condition then
      raise Program_Error with description;
    end if;
  end require;

  procedure test_factory_release_unknown is
    owner : Guiyom.Display.XCB.Provider_Owner;
    provider : Guiyom.Display_Provider.Provider_Access;
    factory : Guiyom.Display_Factory.Factory_Access;
    instance : Guiyom.Display_Factory.Instance_Access;
    diagnostics : Guiyom.Display.Release_Diagnostic_Snapshot;
    outcome : Guiyom.Display_Factory.Release_Preparation_Outcome;
    status : Clair.Status.Code;
    observed : Boolean := False;
  begin
    require (Guiyom.Display.XCB.create_provider (owner) = Clair.Status.OK,
             "XCB Provider creation failed");
    provider := Guiyom.Display.XCB.get_provider (owner);
    require (Guiyom.Display_Provider.acquire (provider.all) = Clair.Status.OK,
             "Provider acquire failed");
    factory := Guiyom.Display_Factory.from_provider (provider);
    require (factory /= null, "XCB Provider lacks Display Factory");
    require (Guiyom.Display_Factory.create_instance (factory.all, instance) =
               Clair.Status.OK and then instance /= null,
             "XCB Factory instance allocation failed");

    Guiyom.Display.Channel_Binding.bind
      (instance.all, channels'unchecked_access);
    Guiyom.Display.startup (instance.all);

    arm (Interfaces.C.int
           (Guiyom.Display_Commands.Channel.get_event_fd (consumer)), 3);
    Guiyom.Display.XCB.Tester.trigger_backend_loop_error_for_test
      (Guiyom.Display.XCB.Context(instance.all));
    for attempt in 1 .. 1_000 loop
      observed := Guiyom.Display.XCB.Tester.cleanup_finished_for_test
        (Guiyom.Display.XCB.Context(instance.all));
      exit when observed;
      delay 0.001;
    end loop;
    require (observed and then failures = 2 and then successes = 0,
             "Factory fixture did not reach native cleanup pending");

    status := Guiyom.Display_Factory.prepare_instance_release
      (factory.all, instance, diagnostics, outcome);
    require
      (status = Clair.Status.OK and then
       outcome = Guiyom.Display_Factory.Release_Outcome_Unknown and then
       diagnostics.teardown.shutdown_failure_count = 1 and then
       instance /= null and then failures = 3 and then
       not Guiyom.Display.XCB.Tester.executor_terminated_for_test
         (Guiyom.Display.XCB.Context(instance.all)) and then
       Guiyom.Display.XCB.Tester.provider_live_instance_count (owner) = 1,
       "Unknown release must retain the exact native XCB callback owner");

    -- Factory Release_Outcome_Unknown is terminal. Never retry the
    -- quarantined release or invoke storage consumption. An isolated child
    -- process is used so the operating system reclaims its native handles.
    Ada.Text_IO.Put_Line ("PASS_FACTORY_UNKNOWN_RELEASE_RETAINED");
    Ada.Text_IO.Flush;
    emergency_exit (0);
  end test_factory_release_unknown;

begin
  require (Guiyom.Events.Queue.initialize (events, 16) = Clair.Status.OK,
           "Event Queue init failed");
  Guiyom.Display_Commands.Channel.initialize
    (shared'unchecked_access, producer, consumer);
  if factory_mode then
    test_factory_release_unknown;
  end if;
  Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (display));
  Guiyom.Display.Channel_Binding.bind (display, channels'unchecked_access);
  if mode = "--startup" then
    arm (Interfaces.C.int
           (Guiyom.Display_Commands.Channel.get_event_fd (consumer)),
         failure_budget);
    Guiyom.Display.XCB.Tester.fail_startup_after_watches_for_test (display);
    begin
      display.startup_backend;
    exception
      when Program_Error =>
        startup_failed := True;
    end;
    require (startup_failed, "Post-watch startup failure not observed");
  else
    display.startup_backend;
    arm (Interfaces.C.int
           (Guiyom.Display_Commands.Channel.get_event_fd (consumer)),
         failure_budget);
    if mode = "--fatal" then
      Guiyom.Display.XCB.Tester.trigger_executor_fatal_for_test (display);
    else
      Guiyom.Display.XCB.Tester.trigger_backend_loop_error_for_test (display);
    end if;
  end if;

  for attempt in 1 .. 1_000 loop
    complete := Guiyom.Display.XCB.Tester.cleanup_finished_for_test (display);
    exit when complete;
    delay 0.001;
  end loop;

  require (complete, "Owner callback cleanup did not finish in bounded time");
  if mode = "--fatal" or else mode = "--startup" then
    require (display.get_backend_crash_count = 1,
             "Expected exactly one owner Ada exception");
    Ada.Text_IO.Put_Line ("PASS_OWNER_EXCEPTION_RECORDED");
  end if;
  Ada.Text_IO.Put_Line
    ("NATIVE_DELETE_FAILURES=" & Interfaces.C.int'image (failures) &
     " RETRY_SUCCESSES=" & Interfaces.C.int'image (successes) &
     " FINALIZE_OK=" &
     Boolean'image
       (Guiyom.Display.XCB.Tester.cleanup_finalize_ok_for_test (display)));

  require (failures = (if persistent then 2 else 1),
           "Initial native deletion failure count differs");
  if persistent then
    require
      (not Guiyom.Display.XCB.Tester.cleanup_finalize_ok_for_test (display),
       "Finalization unexpectedly succeeded with retained source");
    Ada.Text_IO.Put_Line ("OBSERVED_PENDING_NATIVE_CLEANUP");
    Ada.Text_IO.Flush;
    begin
      display.shutdown_backend;
    exception
      when Program_Error =>
        refused := True;
    end;
    require (refused and then failures = failure_budget and then
             not Guiyom.Display.XCB.Tester.executor_terminated_for_test
               (display),
             "Failed retry must retain the original native callback owner");
    Ada.Text_IO.Put_Line ("PASS_RETAINED_AFTER_SECOND_NATIVE_FAILURE");

    -- The test-only injected failures are exhausted. Reuse the same owner
    -- thread for one successful retry before consuming its storage.
    display.shutdown_backend;
    require (successes >= 1,
             "Retained native source was not removed by owner-thread retry");
    Guiyom.Display_Commands.Channel.finalize
      (shared'unchecked_access, producer, consumer);
    require (Guiyom.Events.Queue.finalize (events) = Clair.Status.OK,
             "Event Queue finalization after retry failed");
    Ada.Text_IO.Put_Line ("PASS_OWNER_NATIVE_CLEANUP_RETRY");
    return;
  end if;

  require
    (Guiyom.Display.XCB.Tester.cleanup_finalize_ok_for_test (display)
     and then successes >= 1,
     "Native delete retry failed to finish on original owner");

  display.shutdown_backend;
  Guiyom.Display_Commands.Channel.finalize
    (shared'unchecked_access, producer, consumer);
  require (Guiyom.Events.Queue.finalize (events) = Clair.Status.OK,
           "Event Queue finalization failed");
  Ada.Text_IO.Put_Line ("PASS_NATIVE_CLEANUP_RETRY");

exception
  when error : others =>
    Ada.Text_IO.Put_Line
      ("NATIVE_CLEANUP_PROBE_ERROR: " &
       Ada.Exceptions.exception_information (error));
    Ada.Text_IO.Flush;
    emergency_exit (1);
end Test_XCB_Clair_Cleanup_Probe;

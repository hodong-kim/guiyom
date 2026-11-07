-- Isolated eventfd close-error regression. The native shim closes the valid,
-- exclusively owned descriptor once, then simulates EIO. No OS failure is claimed.
with Ada.Exceptions;
with Ada.Text_IO;
with Clair.Errno;
with Clair.IO;
with Clair.Status;
with Guiyom.Display;
with Guiyom.Display.Reference_Provider;
with Guiyom.Display_Commands;
with Guiyom.Display_Commands.Channel;
with Guiyom.Display_Commands.Channel.Tester.Close_Failure;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Runtime;
with Guiyom.Session;
with Guiyom.Session.Tester;
with Guiyom.Session.Tester.Close_Failure;
with Guiyom.Wakeup;
with Guiyom.Wakeup.Tester.Close_Failure;
with Interfaces.C;

procedure Test_Control_Cleanup_Failure is
  use type Clair.IO.Descriptor;
  use type Clair.Status.Code;
  use type Guiyom.Display_Commands.Command_Access;
  use type Guiyom.Runtime.State;
  use type Interfaces.C.int;

  package Channel renames Guiyom.Display_Commands.Channel;
  package Channel_Probe renames Channel.Tester.Close_Failure;
  package Session_Probe renames Guiyom.Session.Tester.Close_Failure;
  package Wakeup_Probe renames Guiyom.Wakeup.Tester.Close_Failure;

  failed : Natural := 0;
  io_error : constant Clair.Status.Code :=
    Clair.Status.from_errno (Clair.Errno.EIO);

  function open_sentinel return Interfaces.C.int
  with Import, Convention => C,
       External_Name => "guiyom_test_open_close_sentinel";
  function sentinel_is_open (fd : Interfaces.C.int) return Interfaces.C.int
  with Import, Convention => C,
       External_Name => "guiyom_test_close_sentinel_is_open";

  procedure check (condition : Boolean; message : String) is
  begin
    if condition then
      Ada.Text_IO.Put_Line ("PASS: " & message);
    else
      failed := failed + 1;
      Ada.Text_IO.Put_Line ("FAIL: " & message);
    end if;
  end check;

  procedure require_ok (status : Clair.Status.Code; message : String) is
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with message & Clair.Status.Code'image (status);
    end if;
  end require_ok;

  procedure acquire_sentinel (fd : out Clair.IO.Descriptor) is
    result : constant Interfaces.C.int := open_sentinel;
  begin
    if result < 0 then
      raise Program_Error with "Could not exclusively acquire sentinel slot";
    end if;
    fd := Clair.IO.Descriptor(result);
  end acquire_sentinel;

  procedure release_sentinel (fd : in out Clair.IO.Descriptor) is
    owned : constant Clair.IO.Descriptor := fd;
    status : Clair.Status.Code;
  begin
    if owned = Clair.IO.INVALID_DESCRIPTOR then
      return;
    end if;
    fd := Clair.IO.INVALID_DESCRIPTOR;
    status := Clair.IO.close (owned);
    check (status = io_error,
           "sentinel cleanup performs its own single close and simulated EIO");
  end release_sentinel;

  procedure test_wakeup is
    wakeup : Guiyom.Wakeup.Context;
    sentinel : Clair.IO.Descriptor := Clair.IO.INVALID_DESCRIPTOR;
    status : Clair.Status.Code;
  begin
    require_ok (Guiyom.Wakeup.initialize (wakeup), "Wakeup setup failed");
    Wakeup_Probe.move_to_failure_slot (wakeup);
    status := Guiyom.Wakeup.finalize (wakeup);
    check (status = io_error, "native close wrapper reaches real Wakeup EIO path");
    check (Wakeup_Probe.is_quarantined (wakeup),
           "failed Wakeup release retains terminal quarantine");
    check (Guiyom.Wakeup.get_fd (wakeup) = Clair.IO.INVALID_DESCRIPTOR,
           "failed Wakeup release retires numeric descriptor publication");
    acquire_sentinel (sentinel);
    check (Guiyom.Wakeup.finalize (wakeup) = Clair.Status.INVALID_STATE,
           "repeated Wakeup finalization rejects terminal state");
    check (Guiyom.Wakeup.initialize (wakeup) = Clair.Status.INVALID_STATE,
           "quarantined Wakeup cannot reinitialize");
    check (Guiyom.Wakeup.signal (wakeup) = Clair.Status.INVALID_STATE and then
           Guiyom.Wakeup.consume (wakeup) = Clair.Status.INVALID_STATE,
           "quarantined Wakeup rejects signal and consume");
    check (sentinel_is_open (Interfaces.C.int(sentinel)) = 1,
           "repeated Wakeup operations do not close a reused descriptor");
    release_sentinel (sentinel);
  exception
    when others =>
      if Guiyom.Wakeup.is_initialized (wakeup) then
        status := Guiyom.Wakeup.finalize (wakeup);
      end if;
      release_sentinel (sentinel);
      raise;
  end test_wakeup;

  procedure test_empty_channel is
    shared : aliased Channel.Relay;
    prod : Channel.Producer;
    cons : Channel.Consumer;
  begin
    Channel.finalize (null, prod, cons);
    Channel.finalize (shared'unchecked_access, prod, cons);
    Channel.finalize (shared'unchecked_access, prod, cons);
    Channel.initialize (shared'unchecked_access, prod, cons);
    Channel.finalize (shared'unchecked_access, prod, cons);
    Channel.finalize (shared'unchecked_access, prod, cons);
    check (Channel_Probe.is_detached_and_empty (shared, prod, cons),
           "null, never-initialized and successfully emptied cleanup remain valid");
  end test_empty_channel;

  procedure test_channel is
    shared : aliased Channel.Relay;
    prod : Channel.Producer;
    cons : Channel.Consumer;
    command : Guiyom.Display_Commands.Command_Access := null;
    sentinel : Clair.IO.Descriptor := Clair.IO.INVALID_DESCRIPTOR;
    accepted : Boolean;
    raised : Boolean := False;
    settled : Boolean := False;
  begin
    Channel.initialize (shared'unchecked_access, prod, cons);
    Channel_Probe.move_to_failure_slot (shared);
    command := new Guiyom.Display_Commands.Command'
      (kind => Guiyom.Display_Commands.Request_Focus,
       focus => (handle => Guiyom.NULL_WINDOW_HANDLE, timestamp => 1));
    Channel.put (prod, command, accepted);
    if not accepted or else command /= null then
      raise Program_Error with "Channel fixture did not transfer command";
    end if;
    begin
      Channel.finalize (shared'unchecked_access, prod, cons);
    exception
      when Program_Error => raised := True;
    end;
    settled := True;
    check (raised, "Channel procedure reports native wakeup cleanup failure");
    check (Channel_Probe.is_detached_and_empty (shared, prod, cons),
           "Channel drains known commands and detaches both endpoints on EIO");
    check (Channel_Probe.is_quarantined (shared),
           "Channel keeps Wakeup terminal quarantine");
    acquire_sentinel (sentinel);
    raised := False;
    begin
      Channel.finalize (shared'unchecked_access, prod, cons);
    exception
      when Program_Error => raised := True;
    end;
    check (raised, "repeated Channel cleanup retains the failed result");
    check (Channel.finalize_checked (shared'unchecked_access, prod, cons) = io_error,
           "checked Channel cleanup retains exact original EIO");
    raised := False;
    begin
      Channel.initialize (shared'unchecked_access, prod, cons);
    exception
      when Program_Error => raised := True;
    end;
    check (raised, "failed Channel cannot be silently reinitialized");
    check (Channel.finalize_checked (shared'unchecked_access, prod, cons) = io_error,
           "failed reinitialization cannot erase prior Channel cleanup EIO");
    check (sentinel_is_open (Interfaces.C.int(sentinel)) = 1,
           "repeated Channel cleanup never closes the replacement sentinel");
    release_sentinel (sentinel);
  exception
    when others =>
      if command /= null then
        Guiyom.Display_Commands.release (command);
      end if;
      if not settled then
        begin
          Channel.finalize (shared'unchecked_access, prod, cons);
        exception
          when others => null;
        end;
      end if;
      release_sentinel (sentinel);
      raise;
  end test_channel;

  procedure test_session (fail_startup : Boolean := False) is
    runtime : aliased Guiyom.Runtime.Context;
    session : Guiyom.Session.Context;
    owner : Guiyom.Display.Reference_Provider.Provider_Owner;
    profile : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    provider_owned : Boolean := False;
    profile_owned : Boolean := False;
    session_started : Boolean := False;
    sentinel : Clair.IO.Descriptor := Clair.IO.INVALID_DESCRIPTOR;
    status : Clair.Status.Code;
    raised : Boolean := False;

    procedure before_startup (display : in out Guiyom.Display.Context'class) is
      pragma Unreferenced (display);
    begin
      -- Existing hook runs before reference backend task and renderer creation.
      -- This fixture registers no host source and admits no Windows/callers.
      Session_Probe.move_control_to_failure_slot (session);
      if fail_startup then
        raise Constraint_Error with "fixture-owned startup failure";
      end if;
    end before_startup;

    procedure cleanup is
    begin
      Guiyom.Session.Tester.set_display_startup_hook (session, null);
      if session_started then
        begin
          Guiyom.Session.finalize (session);
        exception
          when others => null;
        end;
        session_started := False;
      end if;
      release_sentinel (sentinel);
      if Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Ready then
        require_ok (Guiyom.Runtime.shutdown (runtime), "Runtime shutdown failed");
      end if;
      if Guiyom.Runtime.get_state (runtime) = Guiyom.Runtime.Closing then
        require_ok (Guiyom.Runtime.finalize (runtime), "Runtime release failed");
      end if;
      if profile_owned then
        status := Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize (profile);
        require_ok (status, "Profile release failed");
        profile_owned := False;
      end if;
      if provider_owned then
        status := Guiyom.Display.Reference_Provider.destroy_provider (owner);
        require_ok (status, "Provider release failed");
        provider_owned := False;
      end if;
    end cleanup;
  begin
    require_ok (Guiyom.Display.Reference_Provider.create_provider (owner),
                "Reference Provider setup failed");
    provider_owned := True;
    require_ok (Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize (profile),
                "Profile setup failed");
    profile_owned := True;
    require_ok
      (Guiyom.Runtime.initialize
         (runtime, Guiyom.Display.Reference_Provider.get_provider (owner),
          Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile (profile)),
       "Runtime setup failed");
    Guiyom.Session.Tester.set_display_startup_hook
      (session, before_startup'unrestricted_access);
    if fail_startup then
      begin
        Guiyom.Session.initialize (session, runtime);
      exception
        when error : Constraint_Error =>
          raised := Ada.Exceptions.exception_message (error) =
            "fixture-owned startup failure";
      end;
      Guiyom.Session.Tester.set_display_startup_hook (session, null);
      check (raised, "initialization rollback preserves the original exception");
    else
      Guiyom.Session.initialize (session, runtime);
      session_started := True;
      Guiyom.Session.Tester.set_display_startup_hook (session, null);
      begin
        Guiyom.Session.finalize (session);
      exception
        when Program_Error => raised := True;
      end;
      check (raised, "Session reports control-channel external cleanup failure");
    end if;
    check (Guiyom.Session.get_lifecycle_failure_status (session) = io_error,
           "Session retains original EIO in its existing lifecycle result");
    check (Guiyom.Session.is_closed (session),
           "Session completes independent known cleanup despite retired fd error");
    session_started := not Guiyom.Session.is_closed (session);
    check (Guiyom.Runtime.get_active_session_count (runtime) = 0,
           "Session releases Runtime lease exactly once after control cleanup error");
    check (Session_Probe.control_is_quarantined (session),
           "Session retains the narrow Wakeup quarantine");
    declare
      snapshot : constant Guiyom.Display.Reference_Provider.Diagnostic_Snapshot :=
        Guiyom.Display.Reference_Provider.diagnostics (owner);
    begin
      check (snapshot.live_instances = 0 and then snapshot.destroy_count = 1 and then
             snapshot.worker_start_count = snapshot.worker_stop_count and then
             snapshot.worker_crash_count = 0,
             "reference Display storage and worker settle without a backend crash");
    end;
    acquire_sentinel (sentinel);
    raised := False;
    begin
      Guiyom.Session.finalize (session);
    exception
      when Program_Error => raised := True;
    end;
    check (raised, "closed Session rejects duplicate finalization");
    raised := False;
    begin
      Guiyom.Session.initialize (session, runtime);
    exception
      when Program_Error => raised := True;
    end;
    Guiyom.Session.Tester.set_display_startup_hook (session, null);
    check (raised, "Session cannot reuse a quarantined control Wakeup");
    check (Guiyom.Runtime.get_active_session_count (runtime) = 0,
           "rejected reinitialization does not retain another Runtime lease");
    check (sentinel_is_open (Interfaces.C.int(sentinel)) = 1,
           "Session repeat and rollback do not reclose the reused descriptor");
    cleanup;
  exception
    when others =>
      begin
        cleanup;
      exception
        when others =>
          Ada.Text_IO.Put_Line ("Secondary Session fixture cleanup failed");
      end;
      raise;
  end test_session;
begin
  test_wakeup;
  test_empty_channel;
  test_channel;
  test_session;
  test_session (fail_startup => True);
  if failed /= 0 then
    raise Program_Error with Natural'image (failed) & " cleanup regression checks failed";
  end if;
  Ada.Text_IO.Put_Line ("Control cleanup failure regression passed");
end Test_Control_Cleanup_Failure;

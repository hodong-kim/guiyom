with Ada.Exceptions;
with Ada.Text_IO;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Display;
with Guiyom.Display.Channel_Binding;
with Guiyom.Display.Resource_Pool.Tester;
with Guiyom.Display_Channels;
with Guiyom.Display_Commands.Channel;
with Guiyom.Events;
with Interfaces;
with Interfaces.C;
with System;

package body Tests.Native_Creation_Eventfd is
  package Pool_Test renames Guiyom.Display.Resource_Pool.Tester;
  use type Clair.Status.Code;
  use type Guiyom.Display.Native_Creation_State;
  use type Guiyom.Display.Native_Creation_Outcome;
  use type Guiyom.Display.Native_Completion_Result;
  use type Guiyom.Events.Event_Type;
  use type Guiyom.Window_Handle;
  use type Interfaces.Unsigned_64;
  use type Interfaces.C.int;

  function c_dup (fd : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention => C, External_Name => "dup";
  function c_dup2 (source, target : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention => C, External_Name => "dup2";
  function c_open (path : System.Address; flags : Interfaces.C.int)
    return Interfaces.C.int
    with Import, Convention => C, External_Name => "open";
  function c_close (fd : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention => C, External_Name => "close";

  procedure test_native_wakeup_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    null_path : aliased Interfaces.C.char_array := Interfaces.C.To_C ("/dev/null");
  begin
    for pending in Boolean loop
      declare
        ctx : Pool_Test.Context;
        handle : Guiyom.Window_Handle;
        lease : Guiyom.Display.Resource_Lease;
        queue : aliased Guiyom.Events.Queue.Context;
        consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
        channels : aliased Guiyom.Display_Channels.Bundle :=
          (control_consumer => consumer'unchecked_access,
           event_queue => queue'unchecked_access, ordinary_presentation => null);
        queue_ready : Boolean := False;
        endpoint, backup, readonly_fd : Interfaces.C.int := -1;
        displaced : Boolean := False;
        status : Clair.Status.Code;
        outcome : Guiyom.Display.Native_Creation_Outcome;
        completion : Guiyom.Display.Native_Completion_Result;
        attempt : Guiyom.Display.Native_Creation_Attempt;
        event : Guiyom.Events.Event;
        raised, requested, found : Boolean := False;

        procedure check (condition : Boolean; message : String) is
        begin
          Clair.Test.Assertions.assert_true (reporter, condition, message);
          if not condition then raise Program_Error with message; end if;
        end check;

        procedure require_ok (value : Clair.Status.Code) is
        begin
          if value /= Clair.Status.OK then
            raise Program_Error with "eventfd creation fixture queue failure";
          end if;
        end require_ok;

        procedure close_local (fd : in out Interfaces.C.int) is
          owned : constant Interfaces.C.int := fd;
          result : Interfaces.C.int;
        begin
          if owned < 0 then return; end if;
          fd := -1; -- A failed close must never retry a potentially reused value.
          result := c_close (owned);
          if result /= 0 then raise Program_Error with "fixture close failed"; end if;
        end close_local;

        procedure restore_endpoint is
        begin
          if displaced then
            if c_dup2 (backup, endpoint) /= endpoint then
              raise Program_Error with "fixture endpoint restore failed";
            end if;
            displaced := False;
          end if;
          close_local (backup);
          close_local (readonly_fd);
        end restore_endpoint;

        procedure cleanup is
        begin
          restore_endpoint;
          if Guiyom.Display.is_valid (lease) then Guiyom.Display.release (lease); end if;
          ctx.shutdown;
          if queue_ready then
            status := Guiyom.Events.Queue.finalize (queue);
            queue_ready := False;
            require_ok (status);
          end if;
        end cleanup;
      begin
        require_ok (Guiyom.Events.Queue.initialize (queue, capacity => 4));
        queue_ready := True;
        Guiyom.Display.Channel_Binding.bind
          (ctx, channels'unchecked_access, System'to_address (16#CF01#), 31);
        Pool_Test.prepare_resource
          (ctx, handle, System.Null_Address, System.Null_Address);
        Pool_Test.set_deferred_creation_for_test (ctx, pending);
        if pending then
          outcome := Guiyom.Display.ensure_window_created
            (ctx, handle, (1, 1), "pending OS wake failure");
          check (outcome = Guiyom.Display.Creation_Accepted_Pending,
                 "Delayed completion fixture admits exactly one pending attempt");
        end if;

        -- Exclusive standalone fixture: no backend task, Session driver, callback
        -- or concurrent fd user exists. Retain the exact eventfd file description
        -- before temporarily replacing its numeric slot with an O_RDONLY file.
        -- Wakeup.write now fails with the real OS EBADF path; no production flag.
        endpoint := Interfaces.C.int (Guiyom.Events.Queue.get_event_fd (queue));
        check (endpoint >= 0, "Queue owns a valid eventfd endpoint");
        backup := c_dup (endpoint);
        check (backup >= 0, "Retain exact eventfd across fault injection");
        readonly_fd := c_open (null_path'Address, 0); -- POSIX O_RDONLY.
        check (readonly_fd >= 0, "Own a read-only endpoint for write failure");
        check (c_dup2 (readonly_fd, endpoint) = endpoint,
               "Install only the intended queue endpoint fault");
        displaced := True;
        begin
          if pending then
            attempt := Pool_Test.creation_attempt_for_test (ctx, handle);
            completion := Guiyom.Display.complete_window_creation (ctx, attempt);
            check (completion = Guiyom.Display.Completion_Committed,
                   "Unexpected nonexceptional pending completion result");
          else
            outcome := Guiyom.Display.ensure_window_created
              (ctx, handle, (1, 1), "inline OS wake failure");
            check (outcome = Guiyom.Display.Creation_Complete,
                   "Unexpected nonexceptional inline completion result");
          end if;
        exception
          when Guiyom.Display.External_Failure => raised := True;
        end;
        check (raised, "Real OS wake failure escapes as External_Failure");
        attempt := Pool_Test.creation_attempt_for_test (ctx, handle);
        ctx.acquire_resource_lease (handle, lease);
        check (Guiyom.Display.creation_state (lease) = Guiyom.Display.Creation_Completed,
               "Hard wake failure cannot undo committed native completion");
        Guiyom.Display.release (lease);
        check (Pool_Test.has_pending_realization_for_test (ctx, handle),
               "Hard wake failure retains exact durable Realized slot");
        Guiyom.Display.take_creation_reconciliation (ctx, requested);
        check (requested = pending,
               "Only delayed completion retains its exact recovery debt");
        completion := Guiyom.Display.complete_window_creation (ctx, attempt);
        check (completion = Guiyom.Display.Completion_Duplicate,
               "Duplicate callback cannot retry a failed wake or create new debt");
        Guiyom.Display.take_creation_reconciliation (ctx, requested);
        check (not requested, "Duplicate callback does not regenerate transferred debt");

        restore_endpoint;
        require_ok (Guiyom.Events.Queue.dequeue (queue, event, found));
        check (not found, "Failed empty-queue wake never leaves an accepted queue item");
        -- A distinct explicit executor opportunity, not a retry inside completion.
        ctx.flush_pending_events;
        check (not Pool_Test.has_pending_realization_for_test (ctx, handle),
               "Successful later flush transfers the exact durable slot once");
        require_ok (Guiyom.Events.Queue.dequeue (queue, event, found));
        check (found and then event.kind = Guiyom.Events.Window_Realized and then
          event.window_id = handle and then event.realized.attempt = attempt.serial
          and then event.realized.source_generation = attempt.source_generation,
          "Later admitted event retains exact handle/source/attempt provenance");
        completion := Guiyom.Display.complete_window_creation (ctx, attempt);
        check (completion = Guiyom.Display.Completion_Duplicate,
               "Post-delivery completion remains duplicate");
        ctx.flush_pending_events;
        require_ok (Guiyom.Events.Queue.dequeue (queue, event, found));
        check (not found, "Completion and flush cannot publish a second event");
        check (Pool_Test.creation_call_count_for_test (ctx) = 1,
               "Failure recovery never reacquires native creation");
        cleanup;
      exception
        when primary : others =>
          declare
            saved : Ada.Exceptions.Exception_Occurrence;
          begin
            Ada.Exceptions.Save_Occurrence (saved, primary);
            begin cleanup;
            exception when others =>
              begin Ada.Text_IO.Put_Line ("CREATION_EVENTFD_CLEANUP_FAILED");
              exception when others => null; end;
            end;
            Ada.Exceptions.Reraise_Occurrence (saved);
          end;
      end;
    end loop;
  end test_native_wakeup_failure;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Native creation preserves ownership across actual eventfd write failure",
       test_native_wakeup_failure'access);
  end run;
end Tests.Native_Creation_Eventfd;

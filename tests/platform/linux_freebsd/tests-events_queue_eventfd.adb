-- ============================================================================
-- tests-events_queue_eventfd.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Errno;
with Clair.IO;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Events;
with Interfaces;

package body Tests.Events_Queue_Eventfd is

  use type Guiyom.Events.Event_Type;

  procedure assert_ok
    (reporter : in out Clair.Test.Reporter.Context;
     status   : Clair.Status.Code;
     message  : String) is
  begin
    Clair.Test.Assertions.assert_equal_integer
      (reporter => reporter,
       actual   => Integer(status),
       expected => Integer(Clair.Status.OK),
       message  => message);
  end assert_ok;

  procedure assert_status
    (reporter : in out Clair.Test.Reporter.Context;
     actual   : Clair.Status.Code;
     expected : Clair.Status.Code;
     message  : String) is
  begin
    Clair.Test.Assertions.assert_equal_integer
      (reporter => reporter,
       actual   => Integer(actual),
       expected => Integer(expected),
       message  => message);
  end assert_status;

  procedure assert_eventfd_empty
    (reporter : in out Clair.Test.Reporter.Context;
     queue    : in Guiyom.Events.Queue.Context;
     message  : String)
  is
    value  : aliased Interfaces.Unsigned_64;
    bytes  : Clair.IO.Byte_Count;
    status : Clair.Status.Code;
  begin
    status := Clair.IO.read
      (fd     => Guiyom.Events.Queue.get_event_fd (queue),
       buffer => value'address,
       count  => Clair.IO.Byte_Count(8),
       bytes_read => bytes);

    assert_status
      (reporter,
       status,
       Clair.Status.from_errno (Clair.Errno.EAGAIN),
       message);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(bytes), 0,
       "An empty eventfd returns zero bytes with its would-block status.");
  end assert_eventfd_empty;

  procedure read_eventfd_signal
    (reporter : in out Clair.Test.Reporter.Context;
     queue    : in Guiyom.Events.Queue.Context;
     message  : String)
  is
    value  : aliased Interfaces.Unsigned_64;
    bytes  : Clair.IO.Byte_Count;
    status : Clair.Status.Code;
  begin
    status := Clair.IO.read
      (fd     => Guiyom.Events.Queue.get_event_fd (queue),
       buffer => value'address,
       count  => Clair.IO.Byte_Count(8),
       bytes_read => bytes);

    assert_ok (reporter, status, message);

    Clair.Test.Assertions.assert_equal_integer
      (reporter,
       Integer(bytes),
       8,
       message);
  end read_eventfd_signal;

  procedure write_eventfd_signal
    (reporter : in out Clair.Test.Reporter.Context;
     queue    : in Guiyom.Events.Queue.Context;
     message  : String)
  is
    value  : aliased constant Interfaces.Unsigned_64 := 1;
    bytes  : Clair.IO.Byte_Count;
    status : Clair.Status.Code;
  begin
    status := Clair.IO.write
      (fd     => Guiyom.Events.Queue.get_event_fd (queue),
       buffer => value'address,
       count  => Clair.IO.Byte_Count(8),
       bytes_written => bytes);

    assert_ok (reporter, status, message);

    Clair.Test.Assertions.assert_equal_integer
      (reporter,
       Integer(bytes),
       8,
       message);
  end write_eventfd_signal;

  procedure finalize_queue
    (reporter : in out Clair.Test.Reporter.Context;
     queue    : in out Guiyom.Events.Queue.Context)
  is
    status : constant Clair.Status.Code :=
      Guiyom.Events.Queue.finalize (queue);
  begin
    assert_ok (reporter, status, "event queue finalize must succeed");
  end finalize_queue;

  procedure enqueue_wakes_only_empty_queue
    (reporter : in out Clair.Test.Reporter.Context)
  is
    queue   : Guiyom.Events.Queue.Context;
    event_1 : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion, others => <>);
    event_2 : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Recovery_Tick, others => <>);
    output  : Guiyom.Events.Event;
    success : Boolean;
    status  : Clair.Status.Code;
  begin
    status := Guiyom.Events.Queue.initialize (queue, capacity => 2);
    assert_ok (reporter, status, "event queue initialize must succeed");

    status := Guiyom.Events.Queue.enqueue (queue, event_1, success);
    assert_ok (reporter, status, "first event enqueue must succeed");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, success, True, "first event must be queued");

    status := Guiyom.Events.Queue.enqueue (queue, event_2, success);
    assert_ok (reporter, status, "second event enqueue must succeed");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, success, True, "second event must be queued");

    read_eventfd_signal
      (reporter, queue, "nonempty transition must write one eventfd signal");
    assert_eventfd_empty
      (reporter, queue, "nonempty enqueue must not write a second signal");

    status := Guiyom.Events.Queue.dequeue (queue, output, success);
    assert_ok (reporter, status, "first event dequeue must succeed");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, success, True, "first dequeue must find an event");
    Clair.Test.Assertions.assert_true
      (reporter,
       output.kind = Guiyom.Events.Mouse_Motion,
       "first dequeued event must preserve FIFO order");

    status := Guiyom.Events.Queue.dequeue (queue, output, success);
    assert_ok (reporter, status, "second event dequeue must succeed");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, success, True, "second dequeue must find an event");
    Clair.Test.Assertions.assert_true
      (reporter,
       output.kind = Guiyom.Events.Recovery_Tick,
       "second dequeued event must preserve FIFO order");

    finalize_queue (reporter, queue);
  exception
    when others =>
      declare
        finalize_status : constant Clair.Status.Code :=
          Guiyom.Events.Queue.finalize (queue);
        pragma unreferenced (finalize_status);
      begin
        null;
      end;
      raise;
  end enqueue_wakes_only_empty_queue;

  procedure last_dequeue_drains_eventfd
    (reporter : in out Clair.Test.Reporter.Context)
  is
    queue   : Guiyom.Events.Queue.Context;
    event   : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion, others => <>);
    output  : Guiyom.Events.Event;
    success : Boolean;
    status  : Clair.Status.Code;
  begin
    status := Guiyom.Events.Queue.initialize (queue, capacity => 1);
    assert_ok (reporter, status, "event queue initialize must succeed");

    status := Guiyom.Events.Queue.enqueue (queue, event, success);
    assert_ok (reporter, status, "event enqueue must succeed");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, success, True, "event must be queued");

    status := Guiyom.Events.Queue.dequeue (queue, output, success);
    assert_ok (reporter, status, "event dequeue must succeed");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, success, True, "dequeue must find an event");

    assert_eventfd_empty
      (reporter, queue, "last dequeue must drain eventfd signal");

    finalize_queue (reporter, queue);
  exception
    when others =>
      declare
        finalize_status : constant Clair.Status.Code :=
          Guiyom.Events.Queue.finalize (queue);
        pragma unreferenced (finalize_status);
      begin
        null;
      end;
      raise;
  end last_dequeue_drains_eventfd;

  procedure empty_dequeue_drains_stale_signal
    (reporter : in out Clair.Test.Reporter.Context)
  is
    queue   : Guiyom.Events.Queue.Context;
    output  : Guiyom.Events.Event;
    success : Boolean;
    status  : Clair.Status.Code;
  begin
    status := Guiyom.Events.Queue.initialize (queue, capacity => 1);
    assert_ok (reporter, status, "event queue initialize must succeed");

    write_eventfd_signal
      (reporter, queue, "test setup must write a stale eventfd signal");

    status := Guiyom.Events.Queue.dequeue (queue, output, success);
    assert_ok (reporter, status, "empty dequeue must succeed");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, success, False, "empty dequeue must not find an event");

    assert_eventfd_empty
      (reporter, queue, "empty dequeue must drain stale eventfd signal");

    finalize_queue (reporter, queue);
  exception
    when others =>
      declare
        finalize_status : constant Clair.Status.Code :=
          Guiyom.Events.Queue.finalize (queue);
        pragma unreferenced (finalize_status);
      begin
        null;
      end;
      raise;
  end empty_dequeue_drains_stale_signal;

  procedure signal_if_empty_coalesces_with_queue_readiness
    (reporter : in out Clair.Test.Reporter.Context)
  is
    queue   : Guiyom.Events.Queue.Context;
    event   : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion, others => <>);
    output  : Guiyom.Events.Event;
    success : Boolean;
    status  : Clair.Status.Code;
  begin
    status := Guiyom.Events.Queue.initialize (queue, capacity => 1);
    assert_ok (reporter, status, "event queue initialize must succeed");

    status := Guiyom.Events.Queue.enqueue (queue, event, success);
    assert_ok (reporter, status, "event enqueue must succeed");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, success, True, "event must be queued");

    status := Guiyom.Events.Queue.signal_if_empty (queue);
    assert_ok (reporter, status, "nonempty conditional signal must succeed");

    read_eventfd_signal
      (reporter, queue, "queued work must retain its original signal");
    assert_eventfd_empty
      (reporter, queue, "nonempty conditional signal must not duplicate " &
                        "wakeup");

    status := Guiyom.Events.Queue.signal (queue);
    assert_ok (reporter, status, "test setup must restore queue readiness");

    status := Guiyom.Events.Queue.dequeue (queue, output, success);
    assert_ok (reporter, status, "event dequeue must succeed");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, success, True, "dequeue must find queued event");

    status := Guiyom.Events.Queue.signal_if_empty (queue);
    assert_ok (reporter, status, "empty conditional signal must succeed");
    read_eventfd_signal
      (reporter, queue, "empty queue must accept signal-only opportunity");
    assert_eventfd_empty
      (reporter, queue, "signal-only opportunity must remain coalesced");

    finalize_queue (reporter, queue);
  exception
    when others =>
      declare
        finalize_status : constant Clair.Status.Code :=
          Guiyom.Events.Queue.finalize (queue);
        pragma unreferenced (finalize_status);
      begin
        null;
      end;
      raise;
  end signal_if_empty_coalesces_with_queue_readiness;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Event queue wakes only on empty-to-nonempty transition",
       enqueue_wakes_only_empty_queue'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Event queue drains eventfd on last dequeue",
       last_dequeue_drains_eventfd'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Event queue drains stale wakeup on empty dequeue",
       empty_dequeue_drains_stale_signal'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Signal-only wakeup coalesces with queued readiness",
       signal_if_empty_coalesces_with_queue_readiness'access);
  end run;

end Tests.Events_Queue_Eventfd;

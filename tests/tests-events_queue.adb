-- ============================================================================
-- tests-events_queue.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Events;

package body Tests.Events_Queue is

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




  procedure finalize_queue
    (reporter : in out Clair.Test.Reporter.Context;
     queue    : in out Guiyom.Events.Queue.Context)
  is
    status : constant Clair.Status.Code :=
      Guiyom.Events.Queue.finalize (queue);
  begin
    assert_ok (reporter, status, "event queue finalize must succeed");
  end finalize_queue;

  procedure reject_zero_capacity (reporter : in out Clair.Test.Reporter.Context)
  is
    queue  : Guiyom.Events.Queue.Context;
    status : Clair.Status.Code;
  begin
    status := Guiyom.Events.Queue.initialize (queue, capacity => 0);

    assert_status
      (reporter,
       status,
       Clair.Status.INVALID_ARGUMENT,
       "event queue must reject zero capacity");
  end reject_zero_capacity;




  procedure saturation_preserves_existing_item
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
    status := Guiyom.Events.Queue.initialize (queue, capacity => 1);
    assert_ok (reporter, status, "event queue initialize must succeed");

    status := Guiyom.Events.Queue.enqueue (queue, event_1, success);
    assert_ok (reporter, status, "first event enqueue must succeed");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, success, True, "first event must be queued");

    status := Guiyom.Events.Queue.enqueue (queue, event_2, success);
    assert_ok (reporter, status, "full event enqueue must be nonfatal");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, success, False, "full event queue must reject new item");

    status := Guiyom.Events.Queue.dequeue (queue, output, success);
    assert_ok (reporter, status, "event dequeue must succeed");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, success, True, "dequeue must find original event");
    Clair.Test.Assertions.assert_true
      (reporter,
       output.kind = Guiyom.Events.Mouse_Motion,
       "full enqueue must preserve existing queue contents");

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
  end saturation_preserves_existing_item;

  procedure reserved_admission_survives_normal_saturation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    queue    : Guiyom.Events.Queue.Context;
    normal_1 : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion, others => <>);
    normal_2 : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Enter, others => <>);
    realized : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Window_Realized, others => <>);
    output   : Guiyom.Events.Event;
    success  : Boolean;
    status   : Clair.Status.Code;
  begin
    status := Guiyom.Events.Queue.initialize
      (queue, capacity => 2, reserved_capacity => 1);
    assert_ok (reporter, status, "reserved queue initialize must succeed");

    status := Guiyom.Events.Queue.enqueue (queue, normal_1, success);
    assert_ok (reporter, status, "normal admission must succeed");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, success, True, "normal capacity must accept one event");

    status := Guiyom.Events.Queue.enqueue (queue, normal_2, success);
    assert_ok (reporter, status, "normal saturation must be nonfatal");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, success, False,
       "ordinary producers must not consume reserved capacity");

    status := Guiyom.Events.Queue.enqueue_reserved (queue, realized, success);
    assert_ok (reporter, status, "reserved lifecycle admission must succeed");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, success, True,
       "Window_Realized must use capacity withheld from ordinary traffic");

    status := Guiyom.Events.Queue.enqueue_reserved (queue, realized, success);
    assert_ok (reporter, status, "physical saturation must be nonfatal");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter, success, False,
       "reserved admission must remain bounded by physical queue capacity");

    status := Guiyom.Events.Queue.dequeue (queue, output, success);
    assert_ok (reporter, status, "normal event dequeue must succeed");
    Clair.Test.Assertions.assert_true
      (reporter,
       success and then output.kind = Guiyom.Events.Mouse_Motion,
       "reserved admission must preserve FIFO order");

    status := Guiyom.Events.Queue.dequeue (queue, output, success);
    assert_ok (reporter, status, "realization dequeue must succeed");
    Clair.Test.Assertions.assert_true
      (reporter,
       success and then output.kind = Guiyom.Events.Window_Realized,
       "reserved lifecycle completion must remain in the shared FIFO");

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
  end reserved_admission_survives_normal_saturation;


  procedure double_finalize_reports_invalid_state
    (reporter : in out Clair.Test.Reporter.Context)
  is
    queue  : Guiyom.Events.Queue.Context;
    status : Clair.Status.Code;
  begin
    status := Guiyom.Events.Queue.initialize (queue, capacity => 1);
    assert_ok (reporter, status, "event queue initialize must succeed");

    status := Guiyom.Events.Queue.finalize (queue);
    assert_ok (reporter, status, "event queue finalize must succeed");

    status := Guiyom.Events.Queue.finalize (queue);
    assert_status
      (reporter,
       status,
       Clair.Status.INVALID_STATE,
       "event queue double finalize must report invalid state");
  end double_finalize_reports_invalid_state;

  procedure dispatch_completion_is_separate
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Guiyom.Events.Queue;
    use type Delivery_Id;
    queue : Context;
    item : Guiyom.Events.Event := (kind => Guiyom.Events.None, others => <>);
    first, second, observed, rejected : Delivery_Id;
    success : Boolean;
    result : Clair.Status.Code;
  begin
    result := initialize (queue, 1);
    assert_ok (reporter, result, "Delivery fixture must initialize.");
    result := enqueue (queue, item, success, first);
    assert_ok (reporter, result, "Tracked admission must succeed.");
    result := enqueue (queue, item, success, rejected);
    Clair.Test.Assertions.assert_true
      (reporter, not success and then rejected = NO_DELIVERY,
       "Rejected admission cannot issue a completion identity.");
    result := dequeue (queue, item, success, observed);
    Clair.Test.Assertions.assert_true
      (reporter, success and then first = observed and then
       not delivery_completed (queue, first),
       "Capacity return must not masquerade as event dispatch completion.");
    result := enqueue (queue, item, success, second);
    complete_delivery (queue, first);
    Clair.Test.Assertions.assert_true
      (reporter, delivery_completed (queue, first) and then
       second > first and then not delivery_completed (queue, second),
       "A completed earlier event cannot acknowledge a later queued event.");
    result := dequeue (queue, item, success, observed);
    complete_delivery (queue, observed);
    Clair.Test.Assertions.assert_true
      (reporter, observed = second and then delivery_completed (queue, second),
       "Each admitted FIFO observation keeps its exact completion identity.");
    finalize_queue (reporter, queue);
  exception
    when others =>
      result := finalize (queue);
      raise;
  end dispatch_completion_is_separate;

  procedure native_retirement_keeps_fifo_and_delivery_credits
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Guiyom.Events.Queue;
    use type Delivery_Id;
    queue : Context;
    native_press : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       source => Guiyom.Events.Native_Input, others => <>);
    synthetic_enter : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Enter,
       source => Guiyom.Events.Synthetic_Input, others => <>);
    native_release : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       source => Guiyom.Events.Native_Input, others => <>);
    native_realized : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Window_Realized,
       source => Guiyom.Events.Native_Input, others => <>);
    event_item : Guiyom.Events.Event;
    issued : array (1 .. 4) of Delivery_Id;
    delivered : Delivery_Id;
    success : Boolean;
    status : Clair.Status.Code;
  begin
    status := initialize (queue, 4, reserved_capacity => 1);
    assert_ok (reporter, status, "Native retirement fixture must initialize");

    status := enqueue (queue, native_press, success, issued(1));
    assert_ok (reporter, status, "First native admission must succeed");
    status := enqueue (queue, synthetic_enter, success, issued(2));
    assert_ok (reporter, status, "Synthetic admission must succeed");
    status := enqueue (queue, native_release, success, issued(3));
    assert_ok (reporter, status, "Second native admission must succeed");
    status := enqueue_reserved (queue, native_realized, success);
    assert_ok (reporter, status, "Reserved native realization must be admitted");
    Clair.Test.Assertions.assert_true
      (reporter, success, "Reserved native realization must occupy its slot");

    invalidate_native_observations (queue);
    invalidate_native_observations (queue);

    for index in 1 .. 4 loop
      status := dequeue (queue, event_item, success, delivered);
      assert_ok (reporter, status, "Retired FIFO turn must remain readable");
      Clair.Test.Assertions.assert_true
        (reporter,
         success and then
         (if index = 2 then
            event_item.kind = Guiyom.Events.Mouse_Enter
          else
            event_item.kind = Guiyom.Events.None),
         "Native events become inert without moving the synthetic FIFO turn");
      if index <= 3 then
        Clair.Test.Assertions.assert_true
          (reporter, delivered = issued(index),
           "Retirement must preserve the original delivery identity");
      end if;
      Clair.Test.Assertions.assert_true
        (reporter, not delivery_completed (queue, delivered),
         "Retirement must not falsely complete an undelivered FIFO slot");
      complete_delivery (queue, delivered);
      Clair.Test.Assertions.assert_true
        (reporter, delivery_completed (queue, delivered),
         "Each retired FIFO slot completes at the normal dispatch boundary");
    end loop;

    status := enqueue (queue, native_press, success, delivered);
    assert_ok (reporter, status, "Replacement native admission must succeed");
    Clair.Test.Assertions.assert_true
      (reporter, success, "Retirement must not close future native admission");
    status := dequeue (queue, event_item, success);
    assert_ok (reporter, status, "Replacement native dequeue must succeed");
    Clair.Test.Assertions.assert_true
      (reporter,
       success and then event_item.kind = Guiyom.Events.Mouse_Button_Press,
       "A new generation's input must not inherit a stale tombstone");
    finalize_queue (reporter, queue);
  exception
    when others =>
      status := finalize (queue);
      raise;
  end native_retirement_keeps_fifo_and_delivery_credits;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Native retirement retains FIFO and delivery credits",
       native_retirement_keeps_fifo_and_delivery_credits'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "FIFO admission and dispatch have separate completion",
       dispatch_completion_is_separate'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Event queue rejects zero capacity",
       reject_zero_capacity'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Event queue saturation preserves existing items",
       saturation_preserves_existing_item'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Reserved lifecycle admission survives normal saturation",
       reserved_admission_survives_normal_saturation'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Event queue double finalize reports invalid state",
       double_finalize_reports_invalid_state'access);
  end run;

end Tests.Events_Queue;

-- ============================================================================
-- tests-protocol_event_staging.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Protocol.Event_Staging;
with Guiyom.Events;
with Clair.Status;
with Clair.Test.Assertions;

package body Tests.Protocol_Event_Staging is

  use type Clair.Status.Code;
  use type Guiyom.Events.Event_Type;
  use type Guiyom.Events.Modifier_Observation;

  procedure require_ok
    (status  : Clair.Status.Code;
     message : String) is
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with message;
    end if;
  end require_ok;

  procedure test_expose_survives_discrete_event_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    staging : Guiyom.Protocol.Event_Staging.State;
    queue   : aliased Guiyom.Events.Queue.Context;

    filler : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion, others => <>);

    expose : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Window_Redraw_Needed, others => <>);

    discrete : constant Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Press,
       button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>),
       others => <>);

    output  : Guiyom.Events.Event;
    success : Boolean;
    status  : Clair.Status.Code;
  begin
    status := Guiyom.Events.Queue.initialize (queue, capacity => 1);
    require_ok (status, "event staging queue initialize failed");

    status := Guiyom.Events.Queue.enqueue (queue, filler, success);
    require_ok (status, "event staging filler enqueue failed");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       success,
       True,
       "Test setup must saturate the event queue.");

    Guiyom.Protocol.Event_Staging.stage_expose (staging, expose);

    Guiyom.Protocol.Event_Staging.process_discrete_event
      (self    => staging,
       queue   => queue,
       event   => discrete,
       success => success);

    Clair.Test.Assertions.assert_true
      (reporter,
       staging.has_pending_expose and then
       Guiyom.Protocol.Event_Staging.discrete_delivery_blocked (staging),
       "Older expose and later discrete input must both retain ownership.");

    status := Guiyom.Events.Queue.dequeue (queue, output, success);
    require_ok (status, "event staging filler dequeue failed");

    Guiyom.Protocol.Event_Staging.flush
      (self            => staging,
       queue           => queue,
       clear_on_failed => False);
    status := Guiyom.Events.Queue.dequeue (queue, output, success);
    require_ok (status, "event staging expose dequeue failed");
    Clair.Test.Assertions.assert_true
      (reporter,
       success and then
       output.kind = Guiyom.Events.Window_Redraw_Needed and then
       Guiyom.Protocol.Event_Staging.discrete_delivery_blocked (staging),
       "Older staged expose must transfer before retained discrete input.");

    Guiyom.Protocol.Event_Staging.flush
      (self            => staging,
       queue           => queue,
       clear_on_failed => False);
    status := Guiyom.Events.Queue.dequeue (queue, output, success);
    require_ok (status, "event staging discrete dequeue failed");
    Clair.Test.Assertions.assert_true
      (reporter,
       success and then output.kind = Guiyom.Events.Mouse_Button_Press and then
       not Guiyom.Protocol.Event_Staging.discrete_delivery_blocked (staging),
       "Retained discrete input must transfer after older staged " &
       "observations.");

    status := Guiyom.Events.Queue.finalize (queue);
    require_ok (status, "event staging queue finalize failed");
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
  end test_expose_survives_discrete_event_failure;

  procedure test_saturated_discrete_event_is_retained
    (reporter : in out Clair.Test.Reporter.Context)
  is
    staging : Guiyom.Protocol.Event_Staging.State;
    queue   : aliased Guiyom.Events.Queue.Context;
    filler  : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion, others => <>);
    press   : Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Press,
       timestamp => 77,
       button => (x => 11, y => 17, which => Guiyom.Events.Left,
         modifiers =>
           (standard_known => Guiyom.Events.STANDARD_MOD_ALL,
            standard_active => Guiyom.Events.STANDARD_MOD_SHIFT,
            model_id => Guiyom.Events.X11_CORE_MODIFIER_MODEL_V1,
            model_known => 16#FF#, model_active => 16#81#,
            model_coverage => Guiyom.Events.Complete,
            state_position => Guiyom.Events.Before_Transition)),
       others => <>);
    captured : constant Guiyom.Events.Modifier_Observation := press.button.modifiers;
    sentinel : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Window_Close, others => <>);
    output  : Guiyom.Events.Event;
    success : Boolean;
    status  : Clair.Status.Code;
  begin
    status := Guiyom.Events.Queue.initialize (queue, capacity => 1);
    require_ok (status, "discrete-retention queue initialize failed");

    status := Guiyom.Events.Queue.enqueue (queue, filler, success);
    require_ok (status, "discrete-retention filler enqueue failed");

    Guiyom.Protocol.Event_Staging.process_discrete_event
      (self    => staging,
       queue   => queue,
       event   => press,
       success => success);
    Clair.Test.Assertions.assert_false
      (reporter,
       success,
       "Saturated discrete input must report deferred delivery.");
    -- A later source-state update cannot rewrite the already retained press.
    press.button.modifiers := (others => <>);

    status := Guiyom.Events.Queue.dequeue (queue, output, success);
    require_ok (status, "discrete-retention filler dequeue failed");
    Clair.Test.Assertions.assert_true
      (reporter, success, "Retention test filler must be dequeued.");

    Guiyom.Protocol.Event_Staging.flush
      (self            => staging,
       queue           => queue,
       clear_on_failed => False);

    status := Guiyom.Events.Queue.enqueue (queue, sentinel, success);
    require_ok (status, "discrete-retention sentinel enqueue failed");
    Clair.Test.Assertions.assert_false
      (reporter,
       success,
       "Retained discrete input must reclaim newly available capacity first.");

    status := Guiyom.Events.Queue.dequeue (queue, output, success);
    require_ok (status, "retained discrete input dequeue failed");
    Clair.Test.Assertions.assert_true
      (reporter,
       success and then output.kind = Guiyom.Events.Mouse_Button_Press and then
       output.timestamp = 77 and then output.button.modifiers = captured,
       "Deferred discrete input must be delivered unchanged after capacity " &
       "returns.");

    status := Guiyom.Events.Queue.finalize (queue);
    require_ok (status, "discrete-retention queue finalize failed");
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
  end test_saturated_discrete_event_is_retained;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Expose staging survives safe enqueue failure",
       test_expose_survives_discrete_event_failure'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Saturated discrete input is retained until capacity returns",
       test_saturated_discrete_event_is_retained'access);
  end run;

end Tests.Protocol_Event_Staging;

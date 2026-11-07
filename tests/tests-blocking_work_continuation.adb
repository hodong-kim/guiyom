-- ============================================================================
-- tests-blocking_work_continuation.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Deallocation;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Session.Tester;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session_Internals;

package body Tests.Blocking_Work_Continuation is
  use type Clair.Status.Code;
  use type Guiyom.Session_Internals.Blocking_Work_Item_Access;

  type Step_Count_Array is array (1 .. 11) of Natural;
  protected type Observation_Gate is
    procedure step (identity : Positive);
    procedure finish;
    procedure cancel;
    procedure release_all;
    entry wait_release;
    function steps return Natural;
    function completions return Natural;
    function cancellations return Natural;
    function unrelated_before_repeat return Boolean;
  private
    released : Boolean := False;
    total : Natural := 0;
    completed : Natural := 0;
    cancelled : Natural := 0;
    counts : Step_Count_Array := [others => 0];
    unrelated_seen : Boolean := False;
    fair_repeat : Boolean := False;
    unfair_repeat : Boolean := False;
  end Observation_Gate;

  protected body Observation_Gate is
    procedure step (identity : Positive) is
    begin
      total := total + 1;
      counts (identity) := counts (identity) + 1;
      if identity > 2 then
        unrelated_seen := True;
      elsif counts (identity) > 1 then
        if unrelated_seen then
          fair_repeat := True;
        else
          unfair_repeat := True;
        end if;
      end if;
    end step;
    procedure finish is
    begin
      completed := completed + 1;
    end finish;
    procedure cancel is
    begin
      cancelled := cancelled + 1;
    end cancel;
    procedure release_all is
    begin
      released := True;
    end release_all;
    entry wait_release when released is
    begin
      null;
    end wait_release;
    function steps return Natural is (total);
    function completions return Natural is (completed);
    function cancellations return Natural is (cancelled);
    function unrelated_before_repeat return Boolean is
      (fair_repeat and then not unfair_repeat);
  end Observation_Gate;

  type Step_Work is new Guiyom.Session_Internals.Blocking_Work_Item with record
    observation : access Observation_Gate := null;
    identity : Positive := 1;
    remaining : Natural := 0;
    fail_cancel : Boolean := False;
    fail_run : Boolean := False;
  end record;

  overriding procedure run_blocking (self : in out Step_Work);
  overriding procedure query_blocking_continuation
    (self : Step_Work; pending : in out Boolean);
  overriding procedure cancel_blocking_continuation (self : in out Step_Work);

  overriding procedure run_blocking (self : in out Step_Work) is
  begin
    if self.observation = null or else self.remaining = 0 then
      raise Program_Error with "Continuation test lost live work";
    end if;
    self.observation.step (self.identity);
    self.observation.wait_release;
    if self.fail_run then
      raise Program_Error with "primary continuation fixture failure";
    end if;
    self.remaining := self.remaining - 1;
    if self.remaining = 0 then
      self.observation.finish;
    end if;
  end run_blocking;

  overriding procedure query_blocking_continuation
    (self : Step_Work; pending : in out Boolean) is
  begin
    pending := self.remaining /= 0;
  end query_blocking_continuation;

  overriding procedure cancel_blocking_continuation (self : in out Step_Work) is
  begin
    if self.remaining /= 0 then
      self.observation.cancel;
      if self.fail_cancel then
        raise Program_Error with "secondary continuation cleanup failure";
      end if;
      self.remaining := 0;
    end if;
  end cancel_blocking_continuation;

  procedure Free_Item is new Ada.Unchecked_Deallocation
    (Guiyom.Session_Internals.Blocking_Work_Item'Class,
     Guiyom.Session_Internals.Blocking_Work_Item_Access);

  procedure submit
    (session : in out Guiyom.Session.Context;
     observation : aliased in out Observation_Gate;
     identity : Positive;
     steps : Positive;
     accepted : out Boolean;
     ownership_preserved : out Boolean)
  is
    item : Guiyom.Session_Internals.Blocking_Work_Item_Access :=
      new Step_Work'(observation => observation'Unchecked_Access,
                     identity => identity, remaining => steps, others => <>);
    status : Clair.Status.Code;
  begin
    status := Guiyom.Session.Widget_Bridge.submit_blocking_work
      (session, item, accepted);
    ownership_preserved := (if accepted then item = null else item /= null);
    if item /= null then
      Free_Item (item);
    end if;
    if status /= Clair.Status.OK then
      raise Program_Error with "Continuation fixture submission failed";
    end if;
  exception
    when others =>
      if item /= null then
        Free_Item (item);
      end if;
      raise;
  end submit;

  procedure wait_idle (session : in out Guiyom.Session.Context) is
  begin
    for attempt in 1 .. 5_000 loop
      pragma Unreferenced (attempt);
      exit when Guiyom.Session.Tester.blocking_work_is_idle_for_test (session);
      delay 0.001;
    end loop;
    if not Guiyom.Session.Tester.blocking_work_is_idle_for_test (session) then
      raise Program_Error with "Continuation fixture failed to settle";
    end if;
  end wait_idle;

  procedure test_repeated_transfer (reporter : in out Clair.Test.Reporter.Context) is
    session : aliased Guiyom.Session.Context;
    observation : aliased Observation_Gate;
    initialized : Boolean := False;
    accepted, ownership_preserved : Boolean;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    observation.release_all;
    submit (session, observation, 1, 10_000, accepted, ownership_preserved);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then ownership_preserved,
       "Initial continuation admission must transfer exactly one allocation.");
    wait_idle (session);
    Clair.Test.Assertions.assert_true
      (reporter, observation.steps = 10_000 and then
       observation.completions = 1 and then observation.cancellations = 0,
       "Ten thousand FIFO quanta must retire handoff markers without duplicate completion.");
    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;
  exception
    when others =>
      observation.release_all;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
      raise;
  end test_repeated_transfer;

  procedure test_saturated_fairness (reporter : in out Clair.Test.Reporter.Context) is
    session : aliased Guiyom.Session.Context;
    observation : aliased Observation_Gate;
    initialized : Boolean := False;
    accepted, ownership_preserved : Boolean;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    for identity in 1 .. 2 loop
      submit (session, observation, identity, 3, accepted, ownership_preserved);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then ownership_preserved,
         "Both initial workers must own their admitted continuation.");
    end loop;
    for attempt in 1 .. 2_000 loop
      pragma Unreferenced (attempt);
      exit when observation.steps = 2;
      delay 0.001;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, observation.steps = 2,
       "Both workers must be paused before pending-capacity saturation.");
    for identity in 3 .. 10 loop
      submit (session, observation, identity, 1, accepted, ownership_preserved);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then ownership_preserved,
         "Eight unrelated pending jobs must retain the existing admission bound.");
    end loop;
    submit (session, observation, 11, 1, accepted, ownership_preserved);
    Clair.Test.Assertions.assert_true
      (reporter, not accepted and then ownership_preserved,
       "Eleventh logical item must be rejected without consuming caller ownership.");
    observation.release_all;
    wait_idle (session);
    Clair.Test.Assertions.assert_true
      (reporter, observation.steps = 14 and then
       observation.completions = 10 and then observation.cancellations = 0 and then
       observation.unrelated_before_repeat,
       "Saturated continuations must yield to unrelated FIFO work and lose no accepted quantum.");
    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;
  exception
    when others =>
      observation.release_all;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
      raise;
  end test_saturated_fairness;

  protected type Finalizer_State is
    procedure finish (failed : Boolean);
    function done return Boolean;
    function failed return Boolean;
  private
    is_done : Boolean := False;
    is_failed : Boolean := False;
  end Finalizer_State;
  protected body Finalizer_State is
    procedure finish (failed : Boolean) is
    begin
      is_failed := failed;
      is_done := True;
    end finish;
    function done return Boolean is (is_done);
    function failed return Boolean is (is_failed);
  end Finalizer_State;
  task type Finalizer
    (session : access Guiyom.Session.Context;
     state : access Finalizer_State);
  task body Finalizer is
  begin
    Guiyom.Session.Reference_Runtime_Fixture.finalize (session.all);
    state.finish (False);
  exception
    when others => state.finish (True);
  end Finalizer;

  procedure test_shutdown_cancels (reporter : in out Clair.Test.Reporter.Context) is
    session : aliased Guiyom.Session.Context;
    observation : aliased Observation_Gate;
    state : aliased Finalizer_State;
    initialized : Boolean := False;
    accepted, ownership_preserved : Boolean;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    for identity in 1 .. 2 loop
      submit (session, observation, identity, 10_000, accepted, ownership_preserved);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then ownership_preserved,
         "Shutdown fixture must admit both continuation owners.");
    end loop;
    for attempt in 1 .. 2_000 loop
      pragma Unreferenced (attempt);
      exit when observation.steps = 2;
      delay 0.001;
    end loop;
    declare
      worker : Finalizer (session'Access, state'Access);
      pragma Unreferenced (worker);
    begin
      for attempt in 1 .. 2_000 loop
        pragma Unreferenced (attempt);
        exit when not Guiyom.Session.Tester.blocking_work_is_accepting_for_test (session);
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, not Guiyom.Session.Tester.blocking_work_is_accepting_for_test (session)
         and then not state.done,
         "Shutdown must close admission before waiting for bounded active work.");
      observation.release_all;
    exception
      when others =>
        -- Release borrowed worker gates before Ada waits for the dependent task.
        observation.release_all;
        raise;
    end;
    initialized := False;
    Clair.Test.Assertions.assert_true
      (reporter, state.done and then not state.failed and then
       observation.steps = 2 and then observation.completions = 0 and then
       observation.cancellations = 2,
       "Shutdown must cancel each retained continuation once rather than requeue it.");
  exception
    when others =>
      observation.release_all;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
      raise;
  end test_shutdown_cancels;

  procedure test_cleanup_quarantine
    (reporter : in out Clair.Test.Reporter.Context)
  is
    observation : aliased Observation_Gate;
    item : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
    retained : Boolean;
  begin
    observation.release_all;
    for failed_run in Boolean loop
      item := new Step_Work'
        (observation => observation'Unchecked_Access, identity => 1,
         remaining => 2, fail_cancel => True, fail_run => failed_run);
      Guiyom.Session.Tester.probe_blocking_cleanup_quarantine_for_test (item, retained);
      Clair.Test.Assertions.assert_true
        (reporter, retained and then item /= null and then
         observation.cancellations = (if failed_run then 3 else 1),
         "Failed cleanup must retain its exact work allocation, close admission, and never retry automatically.");
      if item /= null then
        -- Only the fixture can prove and repair its intentionally injected failure.
        Step_Work (item.all).fail_cancel := False;
        item.all.cancel_blocking_continuation;
        Free_Item (item);
      end if;
    end loop;
  exception
    when others =>
      if item /= null then
        Step_Work (item.all).fail_cancel := False;
        item.all.cancel_blocking_continuation;
        Free_Item (item);
      end if;
      raise;
  end test_cleanup_quarantine;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Session blocking continuations retain exact ownership across many quanta",
       test_repeated_transfer'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Session saturated continuations yield fairly without losing admission",
       test_saturated_fairness'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Session shutdown cancels retained continuations",
       test_shutdown_cancels'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Session failed continuation cleanup retains ownership",
       test_cleanup_quarantine'Access);
  end run;
end Tests.Blocking_Work_Continuation;

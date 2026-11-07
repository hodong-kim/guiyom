-- ============================================================================
-- tests-pointer_capture.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;
with Guiyom.Events;
with Guiyom.Protocol.Pointer_Capture;
with Guiyom.Protocol.Pointer_Capture.Tester;
with Clair.Test.Assertions;

package body Tests.Pointer_Capture is
  package Protocol renames Guiyom.Protocol.Pointer_Capture;
  use type Protocol.Claim;
  use type Protocol.Epoch;
  use type Protocol.Outcome;
  use type Protocol.Phase;
  use type System.Address;

  procedure test_exact_replacement_and_closing
    (reporter : in out Clair.Test.Reporter.Context)
  is
    owner : aliased Integer := 0;
    state : Protocol.State;
    first, second, third, displaced : Protocol.Claim;
    result : Protocol.Outcome;
  begin
    Clair.Test.Assertions.assert_true
      (reporter, not Protocol.initialized_locked(state) and then
       not Protocol.held_locked(state, Protocol.NO_CLAIM) and then
       not Protocol.closing_locked(state, Protocol.NO_CLAIM) and then
       not Protocol.observation_current_locked(state, Protocol.NO_OBSERVATION),
       "Uninitialized sentinel probes carry no authority.");
    Protocol.initialize_locked(state, owner'Address);
    Protocol.retire_locked(state, Protocol.NO_CLAIM, result);
    Clair.Test.Assertions.assert_true(reporter, result = Protocol.Obsolete_Claim, "Absent retirement is explicit obsolete authority.");
    Protocol.begin_press_locked(state, Guiyom.Events.Left, first, displaced, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = Protocol.Accepted and then Protocol.initialized_locked(state) and then
       displaced = Protocol.NO_CLAIM and then
       Protocol.held_locked(state, first) and then Protocol.target_of(first) = owner'Address and then
       Protocol.epoch_of(first) = 1,
       "First admission must issue one exact owner-local held claim.");
    Protocol.begin_press_locked(state, Guiyom.Events.Middle, second, displaced, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = Protocol.Accepted and then displaced = first and then
       Protocol.held_locked(state, second) and then not Protocol.held_locked(state, first),
       "Replacement transfers the displaced identity without keeping old authority active.");
    Protocol.retire_locked(state, first, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = Protocol.Obsolete_Claim and then Protocol.held_locked(state, second),
       "Delayed retirement cannot clear same-owner recapture.");
    Protocol.begin_release_locked(state, first, Guiyom.Events.Left, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = Protocol.Obsolete_Claim and then Protocol.held_locked(state, second),
       "An old release cannot terminate a replacement.");
    Protocol.begin_release_locked(state, second, Guiyom.Events.Left, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = Protocol.Unmatched_Button and then Protocol.held_locked(state, second),
       "A different normalized button release preserves the current gesture.");
    Protocol.begin_release_locked(state, second, Guiyom.Events.Middle, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = Protocol.Accepted and then Protocol.closing_locked(state, second) and then
       not Protocol.held_locked(state, second),
       "Closing admits its terminal handler while refusing held updates.");
    Protocol.begin_release_locked(state, second, Guiyom.Events.Middle, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = Protocol.Obsolete_Claim and then Protocol.closing_locked(state, second),
       "Duplicate release must not readmit the terminal action.");
    Protocol.begin_press_locked(state, Guiyom.Events.Right, third, displaced, result);
    Protocol.finish_release_locked(state, second, result);
    Clair.Test.Assertions.assert_true
      (reporter, displaced = second and then result = Protocol.Obsolete_Claim and then Protocol.held_locked(state, third),
       "A release callback's late cleanup must preserve a newer press.");
    Protocol.begin_release_locked(state, third, Guiyom.Events.Right, result);
    Protocol.finish_release_locked(state, third, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = Protocol.Accepted and then Protocol.phase_locked(state) = Protocol.Idle and then
       Protocol.current_claim_locked(state) = Protocol.NO_CLAIM,
       "Exact terminal completion retires only its own current gesture.");
    Protocol.finish_release_locked(state, third, result);
    Clair.Test.Assertions.assert_true(reporter, result = Protocol.Obsolete_Claim, "Duplicate terminal completion is obsolete, never a second admission.");
    Protocol.invalidate_locked(state, displaced);
    Clair.Test.Assertions.assert_true
      (reporter, displaced = third and then Protocol.last_epoch_locked(state) = 4 and then
       Protocol.current_claim_locked(state) = Protocol.NO_CLAIM and then
       not Protocol.completed_locked(state, third),
       "Idle invalidation must return the exact revoked completion witness without manufacturing held authority.");
  end test_exact_replacement_and_closing;

  procedure test_exhaustion_and_owner_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    owner, other_owner : aliased Integer := 0;
    state, other : Protocol.State;
    current, foreign_claim, admitted, displaced : Protocol.Claim;
    result : Protocol.Outcome;
    held_observation, closing_observation, idle_observation : Protocol.Observation;
    raised : Boolean := False;
  begin
    Protocol.initialize_locked(state, owner'Address);
    Protocol.initialize_locked(other, other_owner'Address);
    Protocol.Tester.set_last_epoch_while_idle(state, Protocol.Epoch'Last - 1);
    Protocol.begin_press_locked(state, Guiyom.Events.Left, current, displaced, result);
    Protocol.begin_press_locked(state, Guiyom.Events.Right, admitted, displaced, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = Protocol.Limit_Exceeded and then admitted = Protocol.NO_CLAIM and then
       displaced = Protocol.NO_CLAIM and then Protocol.held_locked(state, current) and then
       Protocol.epoch_of(current) = Protocol.Epoch'Last,
       "Generation exhaustion rejects before changing or displacing the accepted gesture.");
    Protocol.begin_press_locked(other, Guiyom.Events.Left, foreign_claim, displaced, result);
    begin
      Protocol.retire_locked(state, foreign_claim, result);
    exception
      when Program_Error => raised := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, raised and then Protocol.held_locked(state, current),
       "Wrong-owner claim use is a contract violation, not benign supersession.");
    raised := False;
    begin
      Protocol.finish_release_locked(state, current, result);
    exception
      when Program_Error => raised := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, raised and then Protocol.held_locked(state, current),
       "A terminal completion without release admission must not mutate Held state.");
    Protocol.begin_release_locked(state, current, Guiyom.Events.Left, result);
    Protocol.retire_locked(state, current, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = Protocol.Accepted and then Protocol.phase_locked(state) = Protocol.Idle,
       "Even the final representable claim can be cancelled during Closing.");
    Protocol.begin_press_locked(state, Guiyom.Events.Left, admitted, displaced, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = Protocol.Limit_Exceeded and then Protocol.phase_locked(state) = Protocol.Idle,
       "Retirement cannot reset or wrap exhausted issuance authority.");
    Protocol.retire_locked(other, foreign_claim, result);
    Protocol.Tester.set_last_epoch_while_idle(other, Protocol.Epoch'Last - 1);
    Protocol.begin_press_locked(other, Guiyom.Events.Left, current, displaced, result);
    Protocol.observe_locked(other, held_observation, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = Protocol.Accepted and then Protocol.observation_current_locked(other, held_observation),
       "The final Held claim still admits revocable callback observations.");
    Protocol.begin_release_locked(other, current, Guiyom.Events.Left, result);
    Protocol.observe_locked(other, closing_observation, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = Protocol.Accepted and then not Protocol.observation_current_locked(other, held_observation) and then
       Protocol.observation_current_locked(other, closing_observation),
       "At the last epoch, phase change revokes Held observations and admits only the terminal phase.");
    Protocol.finish_release_locked(other, current, result);
    Protocol.observe_locked(other, idle_observation, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = Protocol.Accepted and then
       not Protocol.observation_current_locked(other, held_observation) and then
       not Protocol.observation_current_locked(other, closing_observation) and then
       Protocol.observation_current_locked(other, idle_observation) and then
       Protocol.completed_locked(other, current),
       "Normal completion at the last epoch preserves one exactly revocable completion witness.");
    Protocol.invalidate_locked(other, displaced);
    Clair.Test.Assertions.assert_true
      (reporter, not Protocol.completed_locked(other, current) and then
       not Protocol.observation_current_locked(other, idle_observation),
       "Administrative invalidation at exhausted Idle must revoke both issued observation and completion.");
    Protocol.observe_locked(other, idle_observation, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = Protocol.Limit_Exceeded,
       "Exhausted invalidated Idle must never manufacture fresh observation authority.");
  end test_exhaustion_and_owner_contract;

  procedure test_invalidation_and_quarantine
    (reporter : in out Clair.Test.Reporter.Context)
  is
    owner : aliased Integer := 0;
    state : Protocol.State;
    first, second, displaced : Protocol.Claim;
    result : Protocol.Outcome;
    raised : Boolean := False;
  begin
    begin
      Protocol.initialize_locked(state, System.Null_Address);
    exception
      when Program_Error => raised := True;
    end;
    Clair.Test.Assertions.assert_true(reporter, raised, "Null target identity is never admissible.");
    Protocol.initialize_locked(state, owner'Address);
    Protocol.begin_press_locked(state, Guiyom.Events.Left, first, displaced, result);
    Protocol.invalidate_locked(state, displaced);
    Protocol.begin_press_locked(state, Guiyom.Events.Left, second, displaced, result);
    Protocol.retire_locked(state, first, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = Protocol.Obsolete_Claim and then Protocol.held_locked(state, second),
       "Disable/re-enable or detach/readmission cannot resurrect an invalidated claim.");
    raised := False;
    begin
      Protocol.initialize_locked(state, owner'Address);
    exception
      when Program_Error => raised := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, raised and then Protocol.held_locked(state, second),
       "Reinitialization cannot silently erase an owner's history.");
    Protocol.quarantine_locked(state);
    Clair.Test.Assertions.assert_true
      (reporter, Protocol.phase_locked(state) = Protocol.Quarantined and then
       Protocol.current_claim_locked(state) = second and then
       not Protocol.held_locked(state, second) and then not Protocol.closing_locked(state, second),
       "Quarantine preserves diagnostic identity without leaving live authority.");
    raised := False;
    begin
      Protocol.begin_press_locked(state, Guiyom.Events.Right, first, displaced, result);
    exception
      when Program_Error => raised := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, raised and then Protocol.current_claim_locked(state) = second,
       "An impossible retirement failure cannot be retried as ordinary admission.");
    raised := False;
    begin
      Protocol.invalidate_locked(state, displaced);
    exception
      when Program_Error => raised := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, raised and then Protocol.current_claim_locked(state) = second,
       "Quarantined identity cannot be erased by an ordinary invalidation retry.");
  end test_invalidation_and_quarantine;

  procedure test_idle_observation_invalidation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    owner : aliased Integer := 0;
    state : Protocol.State;
    observation : Protocol.Observation;
    claim, displaced : Protocol.Claim;
    result : Protocol.Outcome;
  begin
    Protocol.initialize_locked(state, owner'Address);
    Protocol.observe_locked(state, observation, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = Protocol.Accepted and then Protocol.observation_current_locked(state, observation),
       "Idle hover may carry exact owner-local observation authority.");
    Protocol.invalidate_locked(state, displaced);
    Clair.Test.Assertions.assert_true
      (reporter, displaced = Protocol.NO_CLAIM and then not Protocol.observation_current_locked(state, observation),
       "Disable/re-enable must invalidate a prior idle hover continuation.");
    Protocol.begin_press_locked(state, Guiyom.Events.Left, claim, displaced, result);
    Protocol.observe_locked(state, observation, result);
    Protocol.begin_release_locked(state, claim, Guiyom.Events.Left, result);
    Clair.Test.Assertions.assert_true
      (reporter, not Protocol.observation_current_locked(state, observation),
       "Held observations cannot survive admission of terminal release.");
    Protocol.observe_locked(state, observation, result);
    Protocol.finish_release_locked(state, claim, result);
    Clair.Test.Assertions.assert_true
      (reporter, not Protocol.observation_current_locked(state, observation),
       "Terminal observation authority ends after exact settlement.");
    Protocol.Tester.set_last_epoch_while_idle(state, Protocol.Epoch'Last - 1);
    Protocol.observe_locked(state, observation, result);
    Protocol.invalidate_locked(state, displaced);
    Clair.Test.Assertions.assert_true
      (reporter, not Protocol.observation_current_locked(state, observation) and then
       Protocol.last_epoch_locked(state) = Protocol.Epoch'Last,
       "Final invalidation advances without wrapping and rejects older idle work.");
    Protocol.observe_locked(state, observation, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = Protocol.Limit_Exceeded and then not Protocol.observation_current_locked(state, observation),
       "Exhausted Idle state must not admit an observation that future invalidation cannot revoke.");
    Protocol.invalidate_locked(state, displaced);
    Clair.Test.Assertions.assert_true
      (reporter, displaced = Protocol.NO_CLAIM and then Protocol.last_epoch_locked(state) = Protocol.Epoch'Last,
       "Invalidation remains available at exhausted authority without wrapping or readmission.");
  end test_idle_observation_invalidation;

  procedure test_long_run_same_owner_reuse
    (reporter : in out Clair.Test.Reporter.Context)
  is
    owner : aliased Integer := 0;
    state : Protocol.State;
    old_claim, current, displaced : Protocol.Claim;
    result : Protocol.Outcome;
  begin
    Protocol.initialize_locked(state, owner'Address);
    for iteration in 1 .. 100_000 loop
      Protocol.begin_press_locked(state, Guiyom.Events.Left, old_claim, displaced, result);
      Protocol.begin_press_locked(state, Guiyom.Events.Right, current, displaced, result);
      Protocol.retire_locked(state, old_claim, result);
      if result /= Protocol.Obsolete_Claim or else not Protocol.held_locked(state, current) then
        raise Program_Error with "Delayed retirement changed a newer long-run claim";
      end if;
      Protocol.begin_release_locked(state, current, Guiyom.Events.Right, result);
      Protocol.finish_release_locked(state, current, result);
      if result /= Protocol.Accepted or else Protocol.last_epoch_locked(state) /= Protocol.Epoch(iteration) * 2 then
        raise Program_Error with "Long-run pointer issuance or settlement lost exact progress";
      end if;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, Protocol.phase_locked(state) = Protocol.Idle and then
       Protocol.current_claim_locked(state) = Protocol.NO_CLAIM and then Protocol.last_epoch_locked(state) = 200_000,
       "100,000 same-owner replacement/late-retirement/closing cycles use bounded state and exact epochs.");
  end test_long_run_same_owner_reuse;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario(reporter, "Pointer claims distinguish replacement and terminal completion", test_exact_replacement_and_closing'Access);
    Clair.Test.Reporter.run_scenario(reporter, "Pointer claims reject exhausted and wrong-owner authority", test_exhaustion_and_owner_contract'Access);
    Clair.Test.Reporter.run_scenario(reporter, "Pointer invalidation and quarantine preserve exact identity", test_invalidation_and_quarantine'Access);
    Clair.Test.Reporter.run_scenario(reporter, "Idle pointer observations cannot outlive invalidation", test_idle_observation_invalidation'Access);
    Clair.Test.Reporter.run_scenario(reporter, "Pointer claims remain exact through 100000 replacement cycles", test_long_run_same_owner_reuse'Access);
  end run;
end Tests.Pointer_Capture;

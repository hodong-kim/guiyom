-- ============================================================================
-- guiyom-protocol-pointer_capture.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Protocol.Pointer_Capture is

  use type System.Address;
  use type Guiyom.Events.Mouse_Button_Kind;

  procedure require_ready (self : State) is
  begin
    if self.target = System.Null_Address then
      raise Program_Error with "Pointer_Capture: uninitialized owner";
    elsif self.current_phase = Quarantined then
      raise Program_Error with "Pointer_Capture: admission is quarantined";
    end if;
  end require_ready;

  procedure validate_claim (self : State; expected : Claim) is
  begin
    if expected = NO_CLAIM then return; end if;
    if expected.target = System.Null_Address or else expected.epoch = NO_EPOCH or else
       expected.target /= self.target
    then
      raise Program_Error with "Pointer_Capture: malformed or wrong-owner claim";
    elsif expected.epoch > self.last_epoch then
      raise Program_Error with "Pointer_Capture: claim was never issued by owner";
    end if;
  end validate_claim;

  function matches (self : State; expected : Claim) return Boolean is
  begin
    validate_claim (self, expected);
    return expected /= NO_CLAIM and then self.current = expected;
  end matches;

  procedure initialize_locked (self : in out State; target : System.Address) is
  begin
    if target = System.Null_Address or else self.target /= System.Null_Address then
      raise Program_Error with "Pointer_Capture: invalid owner initialization";
    end if;
    self.target := target;
  end initialize_locked;

  function initialized_locked (self : State) return Boolean is
    (self.target /= System.Null_Address);

  procedure begin_press_locked
    (self : in out State; button : Guiyom.Events.Mouse_Button_Kind;
     admitted, displaced : out Claim; result : out Outcome) is
  begin
    admitted := NO_CLAIM;
    displaced := NO_CLAIM;
    require_ready (self);
    if self.last_epoch = Epoch'Last then
      result := Limit_Exceeded;
      return;
    end if;
    displaced := self.current;
    self.completed := NO_CLAIM;
    self.last_epoch := self.last_epoch + 1;
    self.current := (self.target, self.last_epoch, button);
    self.current_phase := Held;
    admitted := self.current;
    result := Accepted;
  end begin_press_locked;

  procedure begin_release_locked
    (self : in out State; expected : Claim;
     button : Guiyom.Events.Mouse_Button_Kind; result : out Outcome) is
  begin
    require_ready (self);
    if not matches (self, expected) or else self.current_phase /= Held then
      result := Obsolete_Claim;
    elsif button /= expected.button then
      result := Unmatched_Button;
    else
      self.current_phase := Closing;
      result := Accepted;
    end if;
  end begin_release_locked;

  procedure finish_release_locked
    (self : in out State; expected : Claim; result : out Outcome) is
  begin
    require_ready (self);
    if not matches (self, expected) then
      result := Obsolete_Claim;
    elsif self.current_phase /= Closing then
      raise Program_Error with "Pointer_Capture: terminal handler was not admitted";
    else
      self.completed := expected;
      self.current := NO_CLAIM;
      self.current_phase := Idle;
      result := Accepted;
    end if;
  end finish_release_locked;

  procedure retire_locked
    (self : in out State; expected : Claim; result : out Outcome) is
  begin
    require_ready (self);
    if not matches (self, expected) then
      result := Obsolete_Claim;
    else
      self.completed := NO_CLAIM;
      self.current := NO_CLAIM;
      self.current_phase := Idle;
      result := Accepted;
    end if;
  end retire_locked;

  procedure invalidate_locked (self : in out State; displaced : out Claim) is
  begin
    require_ready (self);
    displaced := (if self.current /= NO_CLAIM then self.current else self.completed);
    self.completed := NO_CLAIM;
    self.current := NO_CLAIM;
    self.current_phase := Idle;
    if self.last_epoch /= Epoch'Last then
      self.last_epoch := self.last_epoch + 1;
    end if;
  end invalidate_locked;

  procedure quarantine_locked (self : in out State) is
  begin
    if self.target = System.Null_Address then
      raise Program_Error with "Pointer_Capture: uninitialized quarantine";
    end if;
    self.completed := NO_CLAIM;
    self.current_phase := Quarantined;
  end quarantine_locked;

  procedure observe_locked
    (self : State; admitted : out Observation; result : out Outcome) is
  begin
    admitted := NO_OBSERVATION;
    require_ready (self);
    if self.current_phase = Idle and then self.last_epoch = Epoch'Last and then
      self.completed = NO_CLAIM
    then
      result := Limit_Exceeded;
    else
      admitted := (self.target, self.last_epoch, self.current_phase);
      result := Accepted;
    end if;
  end observe_locked;

  function observation_current_locked (self : State; expected : Observation) return Boolean is
  begin
    if expected = NO_OBSERVATION then return False; end if;
    if expected.target = System.Null_Address or else expected.target /= self.target or else
       expected.epoch > self.last_epoch
    then
      raise Program_Error with "Pointer_Capture: malformed observation authority";
    end if;
    return self.current_phase /= Quarantined and then
      not (self.current_phase = Idle and then self.last_epoch = Epoch'Last and then
           self.completed = NO_CLAIM) and then
      expected.epoch = self.last_epoch and then expected.observed_phase = self.current_phase;
  end observation_current_locked;

  function held_locked (self : State; expected : Claim) return Boolean is
  begin
    validate_claim (self, expected);
    return self.current_phase = Held and then matches (self, expected);
  end held_locked;

  function closing_locked (self : State; expected : Claim) return Boolean is
  begin
    validate_claim (self, expected);
    return self.current_phase = Closing and then matches (self, expected);
  end closing_locked;

  function completed_locked (self : State; expected : Claim) return Boolean is
  begin
    validate_claim (self, expected);
    return expected /= NO_CLAIM and then self.current_phase = Idle and then
      self.completed = expected;
  end completed_locked;

  function current_claim_locked (self : State) return Claim is (self.current);
  function phase_locked (self : State) return Phase is (self.current_phase);
  function last_epoch_locked (self : State) return Epoch is (self.last_epoch);
  function target_of (value : Claim) return System.Address is (value.target);
  function epoch_of (value : Claim) return Epoch is (value.epoch);
  function button_of (value : Claim) return Guiyom.Events.Mouse_Button_Kind is (value.button);

end Guiyom.Protocol.Pointer_Capture;

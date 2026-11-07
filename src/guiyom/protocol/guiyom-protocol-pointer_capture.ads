-- ============================================================================
-- guiyom-protocol-pointer_capture.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;
with System;
with Guiyom.Events;

package Guiyom.Protocol.Pointer_Capture is

  -- Owner-local transition authority only: no Widget retain, lock, callback,
  -- event queue or resource ownership belongs to this package. The caller
  -- supplies exclusive owner authority for every _locked operation and keeps
  -- the target alive for as long as a Claim can be used. Each target has one State.
  type Epoch is new Interfaces.Unsigned_64;
  NO_EPOCH : constant Epoch := 0;

  type Claim is private;
  NO_CLAIM : constant Claim;
  type Phase is (Idle, Held, Closing, Quarantined);
  type Outcome is (Accepted, Obsolete_Claim, Unmatched_Button, Limit_Exceeded);
  type State is limited private;
  type Observation is private;
  NO_OBSERVATION : constant Observation;

  -- Passive/hover callbacks also need invalidation authority while Idle.
  -- An observation borrows the same retained target as a capture claim.
  -- Equal epoch/phase observations may coexist; this is validity, not event order.
  -- At the final epoch, Idle remains observable only after an exact normal
  -- completion. A separate witness makes administrative invalidation revocable
  -- even when the numeric epoch can no longer advance.
  procedure observe_locked
    (self : State; admitted : out Observation; result : out Outcome);
  function observation_current_locked (self : State; expected : Observation) return Boolean;

  -- Bind one non-null target for this State's entire lifetime. Rebinding or
  -- reinitializing is an internal contract violation, including the same target.
  procedure initialize_locked (self : in out State; target : System.Address);
  function initialized_locked (self : State) return Boolean;

  -- The returned displaced claim belongs to caller retirement. No previous
  -- claim is restored after a later callback failure. Exhaustion mutates nothing.
  procedure begin_press_locked
    (self : in out State; button : Guiyom.Events.Mouse_Button_Kind;
     admitted, displaced : out Claim; result : out Outcome);

  -- Only the initiating normalized button enters Closing. Closing authorizes
  -- the one terminal handler already admitted; it never admits another release
  -- or a held-motion/repeat update. Other remains a coarse normalized kind.
  procedure begin_release_locked
    (self : in out State; expected : Claim;
     button : Guiyom.Events.Mouse_Button_Kind; result : out Outcome);
  procedure finish_release_locked
    (self : in out State; expected : Claim; result : out Outcome);

  -- NO_CLAIM, an invalidated claim, or duplicate completion is Obsolete_Claim;
  -- this is a logical-authority result, not evidence of resource release.
  procedure retire_locked
    (self : in out State; expected : Claim; result : out Outcome);
  -- Administrative invalidation returns the revoked active or completed claim
  -- and advances the local revision even while Idle.
  -- At exhaustion it still retires authority, but cannot admit new idle work.
  procedure invalidate_locked (self : in out State; displaced : out Claim);

  -- An impossible local-retirement failure closes all further admission.
  -- Quarantine does not imply that any external resource has been released.
  procedure quarantine_locked (self : in out State);

  -- Empty/sentinel probes are permitted before initialization and return False.
  -- A nonempty wrong-owner or never-issued claim is a contract violation.
  function held_locked (self : State; expected : Claim) return Boolean;
  function closing_locked (self : State; expected : Claim) return Boolean;
  -- Exact normal-release completion, revoked by the next press,
  -- administrative invalidation or quarantine, including epoch exhaustion.
  function completed_locked (self : State; expected : Claim) return Boolean;
  -- Identity/diagnostic access only: a quarantined State retains this identity.
  -- Use held_locked/closing_locked, not presence, to decide authority.
  function current_claim_locked (self : State) return Claim;
  function phase_locked (self : State) return Phase;
  function last_epoch_locked (self : State) return Epoch;
  function target_of (value : Claim) return System.Address;
  function epoch_of (value : Claim) return Epoch;
  function button_of (value : Claim) return Guiyom.Events.Mouse_Button_Kind;

private
  type Claim is record
    target : System.Address := System.Null_Address;
    epoch : Guiyom.Protocol.Pointer_Capture.Epoch := NO_EPOCH;
    button : Guiyom.Events.Mouse_Button_Kind := Guiyom.Events.Other;
  end record;
  NO_CLAIM : constant Claim := (others => <>);

  type Observation is record
    target : System.Address := System.Null_Address;
    epoch : Guiyom.Protocol.Pointer_Capture.Epoch := NO_EPOCH;
    observed_phase : Phase := Idle;
  end record;
  NO_OBSERVATION : constant Observation := (others => <>);

  type State is limited record
    target : System.Address := System.Null_Address;
    last_epoch : Guiyom.Protocol.Pointer_Capture.Epoch := NO_EPOCH;
    current : Claim := NO_CLAIM;
    completed : Claim := NO_CLAIM;
    current_phase : Phase := Idle;
  end record;

end Guiyom.Protocol.Pointer_Capture;

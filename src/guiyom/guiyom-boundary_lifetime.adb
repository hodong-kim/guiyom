-- ============================================================================
-- guiyom-boundary_lifetime.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Boundary_Lifetime is

  use type System.Address;

  -- Generation is a live-Control validation tag, not allocation identity.
  -- Capability closure permits the same nonzero tag after physical reuse.
  TARGET_LOCAL_GENERATION : constant Generation := 1;

  procedure initialize_locked
    (control : in out Guiyom.Boundary_Lifetime.Control;
     target  : System.Address) is
  begin
    if target = System.NULL_ADDRESS then
      raise Program_Error with
        "Guiyom.Boundary_Lifetime: null target initialization";
    end if;

    if control.current_state = Uninitialized then
      control.target        := target;
      control.generation    := TARGET_LOCAL_GENERATION;
      control.current_state := Live;
    elsif control.target /= target then
      raise Program_Error with
        "Guiyom.Boundary_Lifetime: control target changed";
    end if;
  end initialize_locked;

  procedure validate_identity_locked
    (control    : Guiyom.Boundary_Lifetime.Control;
     target     : System.Address;
     generation : Guiyom.Boundary_Lifetime.Generation) is
  begin
    if control.current_state = Uninitialized or else
       control.target /= target or else
       control.generation /= generation or else
       generation = NULL_GENERATION
    then
      raise Program_Error with
        "Guiyom.Boundary_Lifetime: stale target generation";
    end if;
  end validate_identity_locked;

  function claim_reclaim_hold_if_quiescent_locked
    (control : in out Guiyom.Boundary_Lifetime.Control) return Boolean is
  begin
    if control.current_state = Retiring and then
       control.publication_refs = 0 and then
       control.lease_pins = 0 and then
       control.reclaim_holds = 0
    then
      control.reclaim_holds := 1;
      return True;
    end if;

    return False;
  end claim_reclaim_hold_if_quiescent_locked;

  procedure try_pin
    (control             : in out Guiyom.Boundary_Lifetime.Control;
     target              : System.Address;
     expected_generation : Guiyom.Boundary_Lifetime.Generation;
     actual_generation   : out Guiyom.Boundary_Lifetime.Generation;
     pinned              : out Boolean) is
  begin
    actual_generation := NULL_GENERATION;
    pinned            := False;

    control.mutex.lock;
    begin
      initialize_locked (control, target);

      if control.current_state = Live and then
         (expected_generation = NULL_GENERATION or else
          expected_generation = control.generation)
      then
        if control.lease_pins = Natural'last then
          raise Program_Error with
            "Guiyom.Boundary_Lifetime: lease pin overflow";
        end if;

        control.lease_pins := control.lease_pins + 1;
        actual_generation  := control.generation;
        pinned             := True;
      end if;
    exception
      when others =>
        control.mutex.unlock;
        raise;
    end;
    control.mutex.unlock;
  end try_pin;

  procedure unpin
    (control       : in out Guiyom.Boundary_Lifetime.Control;
     target        : System.Address;
     generation    : Guiyom.Boundary_Lifetime.Generation;
     reclaim_ready : out Boolean) is
  begin
    reclaim_ready := False;

    control.mutex.lock;
    begin
      validate_identity_locked (control, target, generation);

      if control.lease_pins = 0 then
        raise Program_Error with
          "Guiyom.Boundary_Lifetime: unpin without matching pin";
      end if;

      control.lease_pins := control.lease_pins - 1;
      reclaim_ready      :=
        claim_reclaim_hold_if_quiescent_locked (control);
    exception
      when others =>
        control.mutex.unlock;
        raise;
    end;
    control.mutex.unlock;
  end unpin;

  procedure try_acquire_publication
    (control    : in out Guiyom.Boundary_Lifetime.Control;
     target     : System.Address;
     generation : out Guiyom.Boundary_Lifetime.Generation;
     acquired   : out Boolean) is
  begin
    generation := NULL_GENERATION;
    acquired   := False;

    control.mutex.lock;
    begin
      initialize_locked (control, target);

      if control.current_state = Live then
        if control.publication_refs = Natural'last then
          raise Program_Error with
            "Guiyom.Boundary_Lifetime: publication count overflow";
        end if;

        control.publication_refs := control.publication_refs + 1;
        generation               := control.generation;
        acquired                 := True;
      end if;
    exception
      when others =>
        control.mutex.unlock;
        raise;
    end;
    control.mutex.unlock;
  end try_acquire_publication;

  procedure release_publication
    (control       : in out Guiyom.Boundary_Lifetime.Control;
     target        : System.Address;
     generation    : Guiyom.Boundary_Lifetime.Generation;
     reclaim_ready : out Boolean) is
  begin
    reclaim_ready := False;

    control.mutex.lock;
    begin
      validate_identity_locked (control, target, generation);

      if control.publication_refs = 0 then
        raise Program_Error with
          "Guiyom.Boundary_Lifetime: publication release underflow";
      end if;

      control.publication_refs := control.publication_refs - 1;
      reclaim_ready            :=
        claim_reclaim_hold_if_quiescent_locked (control);
    exception
      when others =>
        control.mutex.unlock;
        raise;
    end;
    control.mutex.unlock;
  end release_publication;

  procedure acquire_reclaim_hold
    (control    : in out Guiyom.Boundary_Lifetime.Control;
     target     : System.Address;
     generation : out Guiyom.Boundary_Lifetime.Generation) is
  begin
    generation := NULL_GENERATION;

    control.mutex.lock;
    begin
      initialize_locked (control, target);

      if control.current_state /= Live then
        raise Program_Error with
          "Guiyom.Boundary_Lifetime: reclaim hold requires live target";
      end if;

      if control.reclaim_holds = Natural'last then
        raise Program_Error with
          "Guiyom.Boundary_Lifetime: reclaim hold overflow";
      end if;

      control.reclaim_holds := control.reclaim_holds + 1;
      generation            := control.generation;
    exception
      when others =>
        control.mutex.unlock;
        raise;
    end;
    control.mutex.unlock;
  end acquire_reclaim_hold;

  procedure request_retire
    (control    : in out Guiyom.Boundary_Lifetime.Control;
     target     : System.Address;
     generation : Guiyom.Boundary_Lifetime.Generation) is
  begin
    control.mutex.lock;
    begin
      validate_identity_locked (control, target, generation);

      case control.current_state is
        when Live =>
          control.current_state := Retiring;

        when Retiring =>
          null;

        when Uninitialized | Retired =>
          raise Program_Error with
            "Guiyom.Boundary_Lifetime: invalid retire request";
      end case;
    exception
      when others =>
        control.mutex.unlock;
        raise;
    end;
    control.mutex.unlock;
  end request_retire;

  procedure try_complete_reclaim
    (control    : in out Guiyom.Boundary_Lifetime.Control;
     target     : System.Address;
     generation : Guiyom.Boundary_Lifetime.Generation;
     completed  : out Boolean) is
  begin
    completed := False;

    control.mutex.lock;
    begin
      validate_identity_locked (control, target, generation);

      if control.reclaim_holds = 0 then
        raise Program_Error with
          "Guiyom.Boundary_Lifetime: reclaim without owned hold";
      end if;

      if control.current_state = Retiring and then
         control.publication_refs = 0 and then
         control.lease_pins = 0 and then
         control.reclaim_holds = 1
      then
        control.reclaim_holds := 0;
        control.current_state := Retired;
        completed             := True;
      end if;
    exception
      when others =>
        control.mutex.unlock;
        raise;
    end;
    control.mutex.unlock;
  end try_complete_reclaim;

  procedure abandon_reclaim_hold
    (control       : in out Guiyom.Boundary_Lifetime.Control;
     target        : System.Address;
     generation    : Guiyom.Boundary_Lifetime.Generation;
     reclaim_ready : out Boolean) is
  begin
    reclaim_ready := False;

    control.mutex.lock;
    begin
      validate_identity_locked (control, target, generation);

      if control.reclaim_holds = 0 then
        raise Program_Error with
          "Guiyom.Boundary_Lifetime: reclaim hold underflow";
      end if;

      control.reclaim_holds := control.reclaim_holds - 1;
      reclaim_ready         :=
        claim_reclaim_hold_if_quiescent_locked (control);
    exception
      when others =>
        control.mutex.unlock;
        raise;
    end;
    control.mutex.unlock;
  end abandon_reclaim_hold;

  function current_generation
    (control : in out Guiyom.Boundary_Lifetime.Control;
     target  : System.Address) return Generation
  is
    result : Guiyom.Boundary_Lifetime.Generation;
  begin
    control.mutex.lock;
    begin
      initialize_locked (control, target);
      result := control.generation;
    exception
      when others =>
        control.mutex.unlock;
        raise;
    end;
    control.mutex.unlock;

    return result;
  end current_generation;

  procedure validate_pin
    (control    : in out Guiyom.Boundary_Lifetime.Control;
     target     : System.Address;
     generation : Guiyom.Boundary_Lifetime.Generation) is
  begin
    control.mutex.lock;
    begin
      validate_identity_locked (control, target, generation);

      if control.lease_pins = 0 then
        raise Program_Error with
          "Guiyom.Boundary_Lifetime: lease has no lifetime pin";
      end if;
    exception
      when others =>
        control.mutex.unlock;
        raise;
    end;
    control.mutex.unlock;
  end validate_pin;

  function is_live_pin
    (control    : in out Guiyom.Boundary_Lifetime.Control;
     target     : System.Address;
     generation : Guiyom.Boundary_Lifetime.Generation) return Boolean
  is
    result : Boolean := False;
  begin
    control.mutex.lock;
    begin
      validate_identity_locked (control, target, generation);

      if control.lease_pins = 0 then
        raise Program_Error with
          "Guiyom.Boundary_Lifetime: lease has no lifetime pin";
      end if;

      result := control.current_state = Live;
    exception
      when others =>
        control.mutex.unlock;
        raise;
    end;
    control.mutex.unlock;

    return result;
  end is_live_pin;

  procedure snapshot
    (control          : in out Guiyom.Boundary_Lifetime.Control;
     target           : System.Address;
     generation       : out Guiyom.Boundary_Lifetime.Generation;
     current_state    : out State;
     publication_refs : out Natural;
     lease_pins       : out Natural;
     reclaim_holds    : out Natural) is
  begin
    control.mutex.lock;
    begin
      initialize_locked (control, target);
      generation       := control.generation;
      current_state    := control.current_state;
      publication_refs := control.publication_refs;
      lease_pins       := control.lease_pins;
      reclaim_holds    := control.reclaim_holds;
    exception
      when others =>
        control.mutex.unlock;
        raise;
    end;
    control.mutex.unlock;
  end snapshot;

end Guiyom.Boundary_Lifetime;

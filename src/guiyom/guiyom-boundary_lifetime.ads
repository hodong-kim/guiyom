-- ============================================================================
-- guiyom-boundary_lifetime.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;
with System;

private package Guiyom.Boundary_Lifetime is

  type Generation is new Interfaces.Unsigned_64;
  NULL_GENERATION : constant Generation := 0;

  type State is (Uninitialized, Live, Retiring, Retired);

  type Control is limited private;

  procedure try_pin
    (control             : in out Guiyom.Boundary_Lifetime.Control;
     target              : System.Address;
     expected_generation : Guiyom.Boundary_Lifetime.Generation;
     actual_generation   : out Guiyom.Boundary_Lifetime.Generation;
     pinned              : out Boolean);

  procedure unpin
    (control       : in out Guiyom.Boundary_Lifetime.Control;
     target        : System.Address;
     generation    : Guiyom.Boundary_Lifetime.Generation;
     reclaim_ready : out Boolean);

  procedure try_acquire_publication
    (control           : in out Guiyom.Boundary_Lifetime.Control;
     target            : System.Address;
     generation        : out Guiyom.Boundary_Lifetime.Generation;
     acquired          : out Boolean);

  procedure release_publication
    (control       : in out Guiyom.Boundary_Lifetime.Control;
     target        : System.Address;
     generation    : Guiyom.Boundary_Lifetime.Generation;
     reclaim_ready : out Boolean);

  procedure acquire_reclaim_hold
    (control    : in out Guiyom.Boundary_Lifetime.Control;
     target     : System.Address;
     generation : out Guiyom.Boundary_Lifetime.Generation);

  procedure request_retire
    (control    : in out Guiyom.Boundary_Lifetime.Control;
     target     : System.Address;
     generation : Guiyom.Boundary_Lifetime.Generation);

  procedure try_complete_reclaim
    (control    : in out Guiyom.Boundary_Lifetime.Control;
     target     : System.Address;
     generation : Guiyom.Boundary_Lifetime.Generation;
     completed  : out Boolean);

  procedure abandon_reclaim_hold
    (control       : in out Guiyom.Boundary_Lifetime.Control;
     target        : System.Address;
     generation    : Guiyom.Boundary_Lifetime.Generation;
     reclaim_ready : out Boolean);

  function current_generation
    (control : in out Guiyom.Boundary_Lifetime.Control;
     target  : System.Address) return Generation;

  procedure validate_pin
    (control    : in out Guiyom.Boundary_Lifetime.Control;
     target     : System.Address;
     generation : Guiyom.Boundary_Lifetime.Generation);

  function is_live_pin
    (control    : in out Guiyom.Boundary_Lifetime.Control;
     target     : System.Address;
     generation : Guiyom.Boundary_Lifetime.Generation) return Boolean;

  procedure snapshot
    (control          : in out Guiyom.Boundary_Lifetime.Control;
     target           : System.Address;
     generation       : out Guiyom.Boundary_Lifetime.Generation;
     current_state    : out State;
     publication_refs : out Natural;
     lease_pins       : out Natural;
     reclaim_holds    : out Natural);

private

  type Control is limited record
    mutex            : Guiyom.Mutex;
    current_state    : State := Uninitialized;
    target           : System.Address := System.NULL_ADDRESS;
    generation       : Guiyom.Boundary_Lifetime.Generation := NULL_GENERATION;
    publication_refs : Natural := 0;
    lease_pins       : Natural := 0;
    reclaim_holds    : Natural := 0;
  end record;

end Guiyom.Boundary_Lifetime;

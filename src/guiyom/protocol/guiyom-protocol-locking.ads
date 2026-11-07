-- ============================================================================
-- guiyom-protocol-locking.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Protocol.Locking is

  -- Lock-boundary transition protocol.
  --
  -- This package owns no Widget state and does not acquire locks.  The caller
  -- must hold the required domain synchronization boundary before invoking
  -- procedures whose names end in _locked, except that lease acquisition and
  -- release transitions bracket acquisition and release of the boundary itself.
  --
  -- The protocol makes three rules explicit:
  --
  --   1. A lock release must use the exact target acquired by the matching
  --      lock acquisition.
  --   2. Failed acquisition and release attempts must follow explicit abort
  --      transitions and restore a stable lease state.
  --   3. Lock-boundary initialization is not a general public tree mutation.

  type Lease_State is
    (Inactive,
     Acquiring,
     Active,
     Releasing);

  procedure begin_acquire_locked (state : in out Lease_State);

  procedure commit_acquire_locked
    (state           : in out Lease_State;
     target_acquired : Boolean);

  procedure abort_acquire_locked (state : in out Lease_State);

  procedure begin_release_locked (state : in out Lease_State);

  procedure commit_release_locked
    (state           : in out Lease_State;
     target_released : Boolean);

  procedure abort_release_locked (state : in out Lease_State);

  procedure begin_boundary_initialization_locked (already_initialized : Boolean)
  ;

  procedure commit_boundary_initialization_locked (is_boundary : Boolean);

end Guiyom.Protocol.Locking;

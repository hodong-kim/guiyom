-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
-- Internal synchronous Focus observation, not an application SDK interface.
package Guiyom.Widget.Focus.Prepared is
  -- The caller supplies this Context's actual owner boundary and already holds
  -- its LCBS. Context does not store a second boundary identity. This operation
  -- checks the supplied root is held by the calling task, then copies scalars:
  -- no locks, retains, allocation, callbacks or target-field dereferences.
  -- The borrowed target is protected only by Context's existing hold and must
  -- not escape the synchronous locked operation. It may already be Closing;
  -- the caller must qualify membership/liveness before reading target fields.
  -- A null target carries the current generation, not NO_GENERATION.
  procedure observe_locked
    (self : Context;
     expected_boundary : not null Guiyom.Widget.Widget_Access;
     target : out Guiyom.Widget.Widget_Access;
     generation : out Focus_Generation);
end Guiyom.Widget.Focus.Prepared;

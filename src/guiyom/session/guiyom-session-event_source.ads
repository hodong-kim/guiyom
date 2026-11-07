-- ============================================================================
-- guiyom-session-event_source.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Event_Loop;
with Clair.Status;
with System;

package Guiyom.Session.Event_Source is

  -- Target-selected adapter between a Session processing opportunity and the
  -- host Clair Event Loop.  The adapter borrows both owners until unregister.
  -- Clair Event Loop serialization satisfies the Session dispatch contract;
  -- the adapter does not become a Session execution-boundary owner.
  -- The host must quiesce admitted callbacks as well as unregister future
  -- readiness before completing Session/Event Loop teardown or reinitialization.
  type Context is limited private;

  -- Registration failure may retain a cleanup-only native source. After any
  -- attempted registration, call unregister before releasing either borrowed
  -- owner or the Session notification descriptor. Non-OK is not proof that
  -- nothing was acquired; register rejects reuse until cleanup succeeds.
  function register
    (self       : in out Context;
     event_loop : not null Clair.Event_Loop.Context_Access;
     session    : not null Guiyom.Session.Context_Access)
  return Clair.Status.Code;

  -- Empty cleanup succeeds. A failed removal retains ownership and must not
  -- be followed by Session/Event Loop teardown; the same Context may retry.
  function unregister (self : in out Context) return Clair.Status.Code;

private

  type Context is limited record
    implementation : System.Address := System.NULL_ADDRESS;
  end record;

end Guiyom.Session.Event_Source;

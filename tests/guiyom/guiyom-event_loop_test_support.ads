-- ============================================================================
-- guiyom-event_loop_test_support.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

with Clair.Event_Loop;
with Guiyom.Session.Event_Source;
with Clair.Status;
with System;

package Guiyom.Event_Loop_Test_Support is

  -- Stack-owned fixtures cannot unwind while a source retains their Session.
  -- Production owners may retain and retry; these fixtures fail-stop instead.
  function unregister_or_fail_stop
    (source : in out Guiyom.Session.Event_Source.Context)
    return Clair.Status.Code;

  type Stop_Context is limited record
    main_loop : Clair.Event_Loop.Context_Access := null;
  end record;

  function stop_callback
    (source  : access constant Clair.Event_Loop.Source_Handle;
     context : System.Address) return Clair.Status.Code
  with Convention => C;

end Guiyom.Event_Loop_Test_Support;

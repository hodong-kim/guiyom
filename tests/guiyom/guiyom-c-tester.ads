-- ============================================================================
-- guiyom-c-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Runtime;

package Guiyom.C.Tester is

  procedure reset_adapter_lifecycle_counters;

  function live_adapter_count return Natural;
  function created_adapter_count return Natural;
  function retained_adapter_count return Natural;
  function released_adapter_count return Natural;
  function freed_adapter_count return Natural;

  function context_create_with_runtime
    (result  : Context_Access;
     runtime : aliased in out Guiyom.Runtime.Context)
  return C_Status;

  -- Crash the exact Reference Display owned by this C host, retain a
  -- recoverable external startup failure, and wait for native detachment.
  procedure disconnect_reference_display_for_test (handle : Context);

  procedure set_usable_area_result
    (handle : Context;
     result : Guiyom.Usable_Area_Query_Result);

  procedure set_absolute_position_supported
    (handle    : Context;
     supported : Boolean);

  procedure set_client_size_request_supported
    (handle    : Context;
     supported : Boolean);

  procedure set_non_activating_auxiliary_creation_supported
    (handle    : Context;
     supported : Boolean);

end Guiyom.C.Tester;

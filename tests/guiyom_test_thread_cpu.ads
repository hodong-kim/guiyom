-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- Test-only current native thread observation, never a production clock API.
package Guiyom_Test_Thread_CPU is
  function available return Boolean;
  function now_nanoseconds return Long_Long_Integer;
  function reported_resolution_nanoseconds return Long_Long_Integer;
end Guiyom_Test_Thread_CPU;

-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
package body Guiyom_Test_Thread_CPU is
  function available return Boolean is (False);

  function now_nanoseconds return Long_Long_Integer is
    (raise Program_Error with "DD-08 thread CPU observer unavailable");

  function reported_resolution_nanoseconds return Long_Long_Integer is
    (raise Program_Error with "DD-08 thread CPU observer unavailable");
end Guiyom_Test_Thread_CPU;

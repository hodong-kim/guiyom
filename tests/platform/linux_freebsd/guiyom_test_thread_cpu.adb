-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
with Interfaces.C;

package body Guiyom_Test_Thread_CPU is
  use type Interfaces.C.int;

  function native_sample
    (resolution : Interfaces.C.int;
     nanoseconds : access Interfaces.C.long_long) return Interfaces.C.int
    with Import, Convention => C,
      External_Name => "guiyom_test_thread_cpu_sample";

  function available return Boolean is (True);

  function sample (resolution : Interfaces.C.int) return Long_Long_Integer is
    value : aliased Interfaces.C.long_long := 0;
    status : constant Interfaces.C.int :=
      native_sample (resolution, value'access);
  begin
    if status /= 0 then
      raise Program_Error with
        "DD-08 native thread CPU clock failed; errno" & status'Image;
    end if;
    return Long_Long_Integer(value);
  end sample;

  function now_nanoseconds return Long_Long_Integer is (sample (0));

  function reported_resolution_nanoseconds return Long_Long_Integer is
    (sample (1));
end Guiyom_Test_Thread_CPU;

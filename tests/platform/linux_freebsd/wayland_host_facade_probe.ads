-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
with Interfaces;
package Wayland_Host_Facade_Probe is
  -- Test-only finite process-lifetime qualification; four completed paths per
  -- iteration. Optional quiescent process metrics are not retained-heap proof.
  procedure run
    (iterations : Positive := 1;
     progress_every : Natural := 0;
     rss_limit_bytes : Interfaces.Unsigned_64 := 0);
  -- One connection/Provider/Runtime/Session persists across fresh one-shot targets.
  procedure run_aged(cycles : Positive; progress_every : Positive;
    rss_limit_bytes : Interfaces.Unsigned_64);
end Wayland_Host_Facade_Probe;

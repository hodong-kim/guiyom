-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
package Guiyom_Test_Heap_Snapshot is
  -- Available only with installed client headers and inside Valgrind.
  function available return Boolean;
  -- Synchronous test-only monitor request, outside every Widget LCBS.
  procedure write_snapshot (path : String);
end Guiyom_Test_Heap_Snapshot;

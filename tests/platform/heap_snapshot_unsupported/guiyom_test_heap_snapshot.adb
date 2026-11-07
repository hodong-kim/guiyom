-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
package body Guiyom_Test_Heap_Snapshot is
  function available return Boolean is (False);
  procedure write_snapshot (path : String) is
    pragma Unreferenced (path);
  begin
    raise Program_Error with "DD-08 heap snapshot observer unsupported";
  end write_snapshot;
end Guiyom_Test_Heap_Snapshot;

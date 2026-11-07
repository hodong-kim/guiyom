-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
with Interfaces.C;
with System;

package body Guiyom_Test_Heap_Snapshot is
  use type Interfaces.C.int;
  function native_available return Interfaces.C.int
    with Import, Convention => C,
      External_Name => "guiyom_test_heap_snapshot_available";
  function native_snapshot (path : System.Address) return Interfaces.C.int
    with Import, Convention => C,
      External_Name => "guiyom_test_heap_snapshot";
  function available return Boolean is (native_available /= 0);

  procedure write_snapshot (path : String) is
  begin
    -- Bound before To_C creates a stack/secondary-stack copy. Reject embedded
    -- NUL and monitor-token separators rather than silently truncating a path.
    if path'Length = 0 or else path'Length > 4_000 then
      raise Program_Error with "DD-08 heap snapshot path length invalid";
    end if;
    for value of path loop
      if Character'Pos(value) <= 32 or else Character'Pos(value) = 127 then
        raise Program_Error with "DD-08 heap snapshot path character invalid";
      end if;
    end loop;
    declare
      value : aliased Interfaces.C.char_array := Interfaces.C.To_C(path);
      status : constant Interfaces.C.int := native_snapshot(value'Address);
    begin
      if status /= 0 then
        raise Program_Error with "DD-08 heap snapshot unavailable/failed; errno" &
          status'Image;
      end if;
    end;
  end write_snapshot;
end Guiyom_Test_Heap_Snapshot;

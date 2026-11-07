-- ============================================================================
-- skia-data.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with System;

package Skia.Data is

  type Handle is new System.Address;
  NULL_HANDLE : constant Handle := Handle(System.NULL_ADDRESS);

  -- SkData::MakeFromFileName: one owned reference, or native null.
  -- Path bytes are borrowed through this call and end at the first NUL.
  function make_from_file_name (path : String) return Handle;
  -- Consumes one reference; null accepted. The caller cell is not cleared.
  procedure unref (self : Handle);

end Skia.Data;

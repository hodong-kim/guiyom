-- ============================================================================
-- skia-pixmap.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with Interfaces.C;
with System;

package Skia.Pixmap is

  type Handle is private;
  NULL_HANDLE : constant Handle;

  -- Owns only the descriptor, never the borrowed pixel storage.
  function create return Handle;
  procedure reset (self : Handle);
  procedure destroy (self : in out Handle);

  -- Borrowed read-only pixels; producer mutation/destruction invalidates them.
  function get_addr (self : Handle) return System.Address;
  function get_row_bytes (self : Handle) return Interfaces.C.size_t;
  function get_width (self : Handle) return Integer;
  function get_height (self : Handle) return Integer;

private

  type Handle is new System.Address;
  NULL_HANDLE : constant Handle := Handle(System.NULL_ADDRESS);

end Skia.Pixmap;

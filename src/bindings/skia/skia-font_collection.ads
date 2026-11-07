-- ============================================================================
-- skia-font_collection.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with Skia.FontMgr;
with System;

package Skia.Font_Collection is

  type Handle is new System.Address;
  NULL_HANDLE : constant Handle := Handle(System.NULL_ADDRESS);

  -- Owns one reference; unref releases it and accepts null.
  function create return Handle;
  procedure unref (self : Handle);

  -- Copies a reference to a borrowed nullable manager. Self must be nonnull.
  procedure set_default_font_manager
    (self : Handle;
     mgr  : Skia.FontMgr.Handle);

end Skia.Font_Collection;

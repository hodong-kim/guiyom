-- ============================================================================
-- skia-fontmgr.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with System;

package Skia.FontMgr is

  type Handle is new System.Address;
  NULL_HANDLE : constant Handle := Handle(System.NULL_ADDRESS);

  -- SkFontMgr's inherited public SkRefCntBase::ref (include/core/SkRefCnt.h).
  -- Acquires one native reference; null is accepted like the unref adapter.
  procedure ref (self : Handle);

  -- Releases one owned reference; null is accepted.
  procedure unref (self : Handle);

end Skia.FontMgr;

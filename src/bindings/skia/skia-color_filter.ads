-- ============================================================================
-- skia-color_filter.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with System;

package Skia.Color_Filter is

  type Handle is private;
  NULL_HANDLE : constant Handle;

  -- SkColorFilters::Blend(SkColor, SkBlendMode). The result owns one native
  -- reference when non-null; null is preserved, not fabricated as failure.
  -- Color is unpremultiplied ARGB. Caught bad_alloc raises Storage_Error;
  -- other caught C++ failures raise Program_Error. Native aborts cannot recover.
  function blend
    (color : Skia.Color;
     mode  : Skia.Blend_Mode)
  return Handle;

  -- SkRefCntBase::unref consumes this reference and clears the handle.
  -- NULL_HANDLE is an already-empty value. Copies do not acquire ownership.
  procedure unref (self : in out Handle);

private

  type Handle is new System.Address;
  NULL_HANDLE : constant Handle := Handle(System.NULL_ADDRESS);

end Skia.Color_Filter;

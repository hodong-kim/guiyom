-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
with System;

package Skia.Image_Info is
  type Handle is private;
  NULL_HANDLE : constant Handle;

  -- Owns an opaque SkImageInfo value; no Ada native-layout assumption.
  -- Corresponds to the public two-int overload, including null color space.
  function make_n32_premul
    (width  : Integer;
     height : Integer)
  return Handle;

  -- Destroys the value and clears this ownership cell.
  procedure destroy (self : in out Handle);
private
  type Handle is new System.Address;
  NULL_HANDLE : constant Handle := Handle(System.Null_Address);
end Skia.Image_Info;

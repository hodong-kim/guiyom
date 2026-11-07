-- ============================================================================
-- skia.ads
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
-- MANDATORY: bind only identifiable public APIs of the pinned Skia version.
-- No Guiyom-specific APIs or helpers absent from Skia's public API.
-- ABI marshaling/exception transport is not permission to compose features.
-- Unavoidable exceptions require explicit approval and documented scope.
-- Policy: docs/architecture/package-boundaries.md#skia-binding-boundary
--
with Interfaces.C;
with System;

package Skia is
  pragma preelaborate;

  type Color is new Interfaces.Unsigned_32;

  -- Borrowed byte strings, valid through a synchronous copying setter.
  -- Empty arrays and empty strings are distinct; bytes may include NUL.
  type String_View is record
    data : System.Address;
    size : Interfaces.C.size_t;
  end record
  with convention => c;
  type String_View_Array is array (Natural range <>) of aliased String_View
  with convention => c;

  -- Exact public SK_ScalarInfinity; no finite sentinel or layout policy.
  function scalar_infinity return Float
  with import, convention => c, external_name => "skiada_scalar_infinity";


  -- Exact public SkBlendMode domain; Color_Mode and Xor_Mode avoid Ada names.
  type Blend_Mode is
    (Clear, Src, Dst, Src_Over, Dst_Over, Src_In, Dst_In, Src_Out, Dst_Out,
     Src_ATop, Dst_ATop, Xor_Mode, Plus, Modulate, Screen, Overlay, Darken,
     Lighten, Color_Dodge, Color_Burn, Hard_Light, Soft_Light, Difference,
     Exclusion, Multiply, Hue, Saturation, Color_Mode, Luminosity);
  for Blend_Mode use
    (Clear => 0, Src => 1, Dst => 2, Src_Over => 3, Dst_Over => 4,
     Src_In => 5, Dst_In => 6, Src_Out => 7, Dst_Out => 8, Src_ATop => 9,
     Dst_ATop => 10, Xor_Mode => 11, Plus => 12, Modulate => 13, Screen => 14,
     Overlay => 15, Darken => 16, Lighten => 17, Color_Dodge => 18,
     Color_Burn => 19, Hard_Light => 20, Soft_Light => 21, Difference => 22,
     Exclusion => 23, Multiply => 24, Hue => 25, Saturation => 26,
     Color_Mode => 27, Luminosity => 28);

  type Rect is record
    left   : Interfaces.C.C_float;
    top    : Interfaces.C.C_float;
    right  : Interfaces.C.C_float;
    bottom : Interfaces.C.C_float;
  end record;
  pragma convention (c, Rect);

  TRANSPARENT : constant Color := 16#00000000#;
  BLACK       : constant Color := 16#FF000000#;
  WHITE       : constant Color := 16#FFFFFFFF#;
  RED         : constant Color := 16#FFFF0000#;
  BLUE        : constant Color := 16#FF0000FF#;
  GREEN       : constant Color := 16#FF00FF00#;

  function make_color
    (a : Interfaces.Unsigned_8;
     r : Interfaces.Unsigned_8;
     g : Interfaces.Unsigned_8;
     b : Interfaces.Unsigned_8)
  return Color;

end Skia;

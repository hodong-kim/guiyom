-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
-- Internal fixed-composition arithmetic; not a supported SDK capability API.
package Guiyom.Widget.Layout.Numeric_Admission is
  type Operand_Bounds is array (Positive range <>) of Guiyom.Extent;
  -- Immutable per-measure derived limits, not a persistent scale cache.
  -- Default values are unprepared and reject use as a contract error.
  type Prepared_Limits is private;
  function prepare (display_scale : Guiyom.Rational_Scale)
    return Prepared_Limits;

  -- Each element bounds one absolute logical operand along a paint path.
  -- The caller proves at most 16 binary32 roundings per term, including scale
  -- construction, casts, affine composition and final projection. The supplied
  -- bounds must cover every admitted arrangement, not only a zero allocation.
  -- Native bound describes inspected stored-paint operands, not shaping error.
  function supported
    (operands : Operand_Bounds;
     native_bound : Guiyom.Coord;
     limits : Prepared_Limits) return Boolean;

  function supported
    (operands : Operand_Bounds;
     native_bound : Guiyom.Coord;
     display_scale : Guiyom.Rational_Scale) return Boolean;

private
  type Prepared_Limits is record
    native_limit : Guiyom.Coord := -1;
    affine_threshold : Wide_Unsigned := ZERO_WIDE;
  end record;
end Guiyom.Widget.Layout.Numeric_Admission;

-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Layout.Numeric_Admission is
  use type Interfaces.Unsigned_64;
  pragma Compile_Time_Error
    (Float'Machine_Radix /= 2 or else Float'Machine_Mantissa /= 24,
     "Fixed paint admission requires binary32 Guiyom Float conversions");

  function floor_log2 (value : U64) return Natural is
    remaining : U64 := value;
    result : Natural := 0;
  begin
    if value = 0 then
      raise Program_Error with "Numeric admission: zero logarithm";
    end if;
    while remaining > 1 loop
      remaining := Interfaces.Shift_Right(remaining, 1);
      result := result + 1;
    end loop;
    return result;
  end floor_log2;

  function shift (value : Wide_Unsigned; count : Natural)
    return Wide_Unsigned
  is
    result : Wide_Unsigned := value;
  begin
    -- All callers shift a positive Int64 by at most 62 places, or 1 by
    -- at most 85 places. No two-limb overflow is possible.
    for i in 1 .. count loop
      result := add_wide(result, result);
    end loop;
    return result;
  end shift;

  function scale_upper_exponent (value : Guiyom.Rational_Scale)
    return Integer
  is
    numerator : constant U64 := U64(value.numerator);
    denominator : constant U64 := U64(value.denominator);
    candidate : constant Integer :=
      Integer(floor_log2(numerator)) - Integer(floor_log2(denominator));
    left : Wide_Unsigned := to_wide(numerator);
    right : Wide_Unsigned := to_wide(denominator);
  begin
    if candidate >= 0 then
      right := shift(right, Natural(candidate));
    else
      left := shift(left, Natural(-candidate));
    end if;
    if less_than(left => right, right => left) then
      return candidate + 1;
    end if;
    return candidate;
  end scale_upper_exponent;

  function prepare (display_scale : Guiyom.Rational_Scale)
    return Prepared_Limits
  is
    exponent, native_power, affine_power : Integer;
    result : Prepared_Limits;
  begin
    Guiyom.validate (display_scale);
    exponent := scale_upper_exponent (display_scale);
    native_power := 21 - exponent;
    -- floor(log2(B)) - 23 + exponent <= -3 for positive B is
    -- exactly B <= 2**(21-exponent)-1. Zero's subnormal spacing
    -- is admitted throughout the valid positive Int64 scale domain.
    if native_power >= 63 then
      result.native_limit := Guiyom.Coord'Last;
    elsif native_power <= 0 then
      result.native_limit := 0;
    else
      result.native_limit := Guiyom.Coord
        (Interfaces.Shift_Left (U64(1), Natural(native_power)) - 1);
    end if;
    affine_power := 22 - exponent;
    -- For a negative power, a nonnegative integer is below that threshold
    -- iff it is zero; strict comparison with one is equivalent.
    result.affine_threshold :=
      shift (to_wide (1), Natural(Integer'Max (0, affine_power)));
    return result;
  end prepare;

  function supported
    (operands : Operand_Bounds;
     native_bound : Guiyom.Coord;
     limits : Prepared_Limits) return Boolean
  is
    total, weighted : Wide_Unsigned := ZERO_WIDE;
  begin
    if limits.native_limit < 0 then
      raise Program_Error with "Numeric admission: limits are unprepared";
    end if;
    if operands'Length > 16 then
      raise Program_Error with "Numeric admission: fixed paint path exceeded";
    end if;
    if native_bound < 0 or else native_bound > limits.native_limit then
      return False;
    end if;

    for value of operands loop
      total := add_wide(total, to_wide(U64(value)));
    end loop;
    -- gamma_16 = 16u/(1-16u) < 17u, u=2^-24. This bounds the
    -- normwise contribution of every admitted term without assuming an
    -- exact Long_Float evaluation. Sixteen Int64 operands and factor 17
    -- require fewer than 72 bits. Four doublings plus the original sum
    -- are exactly the same integer product, without seventeen additions.
    weighted := total;
    for i in 1 .. 4 loop
      weighted := add_wide(weighted, weighted);
    end loop;
    weighted := add_wide(weighted, total);
    -- Strict inequality leaves a gap of at least 2^(exponent-24).
    -- Up to 256 subnormal contributions, including amplification before
    -- final display scale, total <= 2^-141 * max(1, 2^exponent).
    -- For exponent < 0 the gap is >= 2^-87; otherwise both terms scale
    -- alike and 2^-24 > 2^-141. Thus underflow cannot cross 1/4 pixel.
    return less_than(weighted, limits.affine_threshold);
  end supported;

  function supported
    (operands : Operand_Bounds;
     native_bound : Guiyom.Coord;
     display_scale : Guiyom.Rational_Scale) return Boolean is
  begin
    return supported (operands, native_bound, prepare (display_scale));
  end supported;
end Guiyom.Widget.Layout.Numeric_Admission;

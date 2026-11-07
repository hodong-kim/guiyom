--  ===========================================================================
--  guiyom-widget-layout.adb
--  Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
--  STRICTLY CONFIDENTIAL & PROPRIETARY
--  ===========================================================================
package body Guiyom.Widget.Layout is

  use type U64;

  function inset_total
    (before : Guiyom.Extent;
     after  : Guiyom.Extent) return Guiyom.Extent is
  begin
    if before > Guiyom.Extent'last - after then
      return Guiyom.Extent'last;
    end if;
    return before + after;
  end inset_total;

  function resolve_inner_axis
    (total  : Guiyom.Extent;
     before : Guiyom.Extent;
     after  : Guiyom.Extent) return Inner_Axis
  is
    padding : constant Guiyom.Extent := inset_total (before, after);
  begin
    return
      (offset => Guiyom.Extent'min (before, total),
       extent => (if padding >= total then 0 else total - padding));
  end resolve_inner_axis;

  function less_than
    (left  : Wide_Unsigned;
     right : Wide_Unsigned) return Boolean is
  begin
    return left.high < right.high or else
      (left.high = right.high and then left.low < right.low);
  end less_than;

  function is_zero (value : Wide_Unsigned) return Boolean is
  begin
    return value.high = 0 and then value.low = 0;
  end is_zero;

  function add_wide
    (left  : Wide_Unsigned;
     right : Wide_Unsigned) return Wide_Unsigned
  is
    result : Wide_Unsigned;
    carry  : U64 := 0;
  begin
    result.low := left.low + right.low;
    if result.low < left.low then
      carry := 1;
    end if;

    if left.high > U64'last - right.high then
      raise Constraint_Error with "Guiyom.Layout: wide aggregate overflow";
    end if;

    result.high := left.high + right.high;
    if carry /= 0 then
      if result.high = U64'last then
        raise Constraint_Error with "Guiyom.Layout: wide aggregate overflow";
      end if;
      result.high := result.high + 1;
    end if;

    return result;
  end add_wide;

  function subtract_wide
    (left  : Wide_Unsigned;
     right : Wide_Unsigned) return Wide_Unsigned
  is
    result : Wide_Unsigned;
    borrow : U64 := 0;
  begin
    if less_than (left, right) then
      raise Constraint_Error with "Guiyom.Layout: negative wide subtraction";
    end if;

    if left.low < right.low then
      borrow := 1;
    end if;

    result.low  := left.low - right.low;
    result.high := left.high - right.high;
    if borrow /= 0 then
      result.high := result.high - 1;
    end if;

    return result;
  end subtract_wide;

  function to_wide (value : U64) return Wide_Unsigned is
  begin
    return (high => 0, low => value);
  end to_wide;

  procedure add_modulo
    (left        : Wide_Unsigned;
     right       : Wide_Unsigned;
     modulus     : Wide_Unsigned;
     result      : out Wide_Unsigned;
     quotient    : out U64)
  is
    threshold : Wide_Unsigned;
  begin
    if is_zero (modulus) or else
       not less_than (left, modulus) or else
       less_than (modulus, right)
    then
      raise Constraint_Error with "Guiyom.Layout: invalid modular addition";
    end if;

    threshold := subtract_wide (modulus, right);
    if not less_than (left, threshold) then
      result   := subtract_wide (left, threshold);
      quotient := 1;
    else
      result   := add_wide (left, right);
      quotient := 0;
    end if;
  end add_modulo;

  function multiply_divide_floor
    (amount : Guiyom.Extent;
     prefix : Wide_Unsigned;
     total  : Wide_Unsigned) return Guiyom.Extent
  is
    amount_bits : constant U64 := U64(amount);
    remainder   : Wide_Unsigned := ZERO_WIDE;
    next_value  : Wide_Unsigned;
    quotient    : U64 := 0;
    carry       : U64;
  begin
    if is_zero (total) or else less_than (total, prefix) then
      raise Constraint_Error with "Guiyom.Layout: invalid proportional divisor";
    end if;

    for bit in reverse 0 .. 63 loop
      if quotient > U64'last / 2 then
        raise Constraint_Error with
          "Guiyom.Layout: proportional result overflow";
      end if;
      quotient := quotient * 2;

      add_modulo (remainder, remainder, total, next_value, carry);
      remainder := next_value;
      if carry > U64'last - quotient then
        raise Constraint_Error with
          "Guiyom.Layout: proportional result overflow";
      end if;
      quotient := quotient + carry;

      if (Interfaces.Shift_Right (amount_bits, bit) and 1) /= 0 then
        add_modulo (remainder, prefix, total, next_value, carry);
        remainder := next_value;
        if carry > U64'last - quotient then
          raise Constraint_Error with
            "Guiyom.Layout: proportional result overflow";
        end if;
        quotient := quotient + carry;
      end if;
    end loop;

    if quotient > U64(Guiyom.Extent'last) then
      raise Constraint_Error with
        "Guiyom.Layout: proportional result overflow";
    end if;

    return Guiyom.Extent(quotient);
  end multiply_divide_floor;

  function saturating_multiply_divide_ceil
    (amount     : Guiyom.Extent;
     multiplier : U64;
     divisor    : U64) return Guiyom.Extent
  is
    whole      : U64;
    remainder  : U64;
    base       : U64 := 0;
    fractional : Guiyom.Extent := 0;
  begin
    if divisor = 0 then
      raise Constraint_Error with "Guiyom.Layout: zero proportional divisor";
    end if;
    if amount = 0 or else multiplier = 0 then
      return 0;
    end if;

    whole     := multiplier / divisor;
    remainder := multiplier mod divisor;

    if whole /= 0 then
      if U64(amount) > U64(Guiyom.Extent'last) / whole then
        return Guiyom.Extent'last;
      end if;
      base := U64(amount) * whole;
    end if;

    if remainder /= 0 then
      fractional := amount - multiply_divide_floor
        (amount,
         to_wide (divisor - remainder),
         to_wide (divisor));
    end if;

    if base > U64(Guiyom.Extent'last) - U64(fractional) then
      return Guiyom.Extent'last;
    end if;
    return Guiyom.Extent(base + U64(fractional));
  end saturating_multiply_divide_ceil;

end Guiyom.Widget.Layout;

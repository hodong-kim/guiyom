-- ============================================================================
-- guiyom.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom is

  use type Interfaces.Integer_64;

  protected body Mutex is

    entry lock when not is_locked is
    begin
      is_locked := True;
    end lock;

    procedure unlock is
    begin
      is_locked := False;
    end unlock;

  end Mutex;

  function is_valid (scale : Rational_Scale) return Boolean is
  begin
    return scale.numerator > 0;
  end is_valid;

  procedure validate (scale : Rational_Scale) is
  begin
    if not is_valid (scale) then
      raise Constraint_Error with
        "Guiyom: rational scale numerator must be positive.";
    end if;
  end validate;

  function checked_scaled_product
    (logical : Coord;
     scale   : Rational_Scale) return Interfaces.Integer_64
  is
    value : constant Interfaces.Integer_64 :=
      Interfaces.Integer_64(logical);
    numerator : constant Interfaces.Integer_64 := scale.numerator;
  begin
    validate (scale);

    if value > 0 and then
       value > Interfaces.Integer_64'last / numerator
    then
      raise Constraint_Error with
        "Guiyom: logical-to-physical multiplication overflow.";
    elsif value < 0 and then
          value < Interfaces.Integer_64'first / numerator
    then
      raise Constraint_Error with
        "Guiyom: logical-to-physical multiplication overflow.";
    end if;

    return value * numerator;
  end checked_scaled_product;

  function to_physical_floor
    (logical : Coord;
     scale   : Rational_Scale) return Physical_Coord
  is
    denominator : constant Interfaces.Integer_64 :=
      Interfaces.Integer_64(scale.denominator);
    product : constant Interfaces.Integer_64 :=
      checked_scaled_product (logical, scale);
    quotient  : Interfaces.Integer_64 := product / denominator;
    remainder : constant Interfaces.Integer_64 := product rem denominator;
  begin
    if remainder < 0 then
      quotient := quotient - 1;
    end if;

    return Physical_Coord(quotient);
  end to_physical_floor;

  function to_physical_ceiling
    (logical : Coord;
     scale   : Rational_Scale) return Physical_Coord
  is
    denominator : constant Interfaces.Integer_64 :=
      Interfaces.Integer_64(scale.denominator);
    product : constant Interfaces.Integer_64 :=
      checked_scaled_product (logical, scale);
    quotient  : Interfaces.Integer_64 := product / denominator;
    remainder : constant Interfaces.Integer_64 := product rem denominator;
  begin
    if remainder > 0 then
      quotient := quotient + 1;
    end if;

    return Physical_Coord(quotient);
  end to_physical_ceiling;

  function to_physical_nearest
    (logical : Coord;
     scale   : Rational_Scale) return Physical_Coord
  is
    denominator : constant Interfaces.Integer_64 :=
      Interfaces.Integer_64(scale.denominator);
    product : constant Interfaces.Integer_64 :=
      checked_scaled_product (logical, scale);
    quotient  : Interfaces.Integer_64 := product / denominator;
    remainder : constant Interfaces.Integer_64 := product rem denominator;
    magnitude : Interfaces.Integer_64;
    threshold : constant Interfaces.Integer_64 :=
      denominator / 2 + denominator rem 2;
  begin
    if remainder < 0 then
      magnitude := -remainder;
    else
      magnitude := remainder;
    end if;

    if magnitude >= threshold then
      if remainder < 0 then
        quotient := quotient - 1;
      elsif remainder > 0 then
        quotient := quotient + 1;
      end if;
    end if;

    return Physical_Coord(quotient);
  end to_physical_nearest;

  function checked_inverse_scaled_product
    (physical : Physical_Coord;
     scale    : Rational_Scale) return Interfaces.Integer_64
  is
    value : constant Interfaces.Integer_64 :=
      Interfaces.Integer_64(physical);
    denominator : constant Interfaces.Integer_64 :=
      Interfaces.Integer_64(scale.denominator);
  begin
    validate (scale);

    if value > 0 and then
       value > Interfaces.Integer_64'last / denominator
    then
      raise Constraint_Error with
        "Guiyom: physical-to-logical multiplication overflow.";
    elsif value < 0 and then
          value < Interfaces.Integer_64'first / denominator
    then
      raise Constraint_Error with
        "Guiyom: physical-to-logical multiplication overflow.";
    end if;

    return value * denominator;
  end checked_inverse_scaled_product;

  function to_logical_nearest
    (physical : Physical_Coord;
     scale    : Rational_Scale) return Coord
  is
    numerator : constant Interfaces.Integer_64 := scale.numerator;
    product : constant Interfaces.Integer_64 :=
      checked_inverse_scaled_product (physical, scale);
    quotient  : Interfaces.Integer_64 := product / numerator;
    remainder : constant Interfaces.Integer_64 := product rem numerator;
    magnitude : Interfaces.Integer_64;
    threshold : constant Interfaces.Integer_64 :=
      numerator / 2 + numerator rem 2;
  begin
    if remainder < 0 then
      magnitude := -remainder;
    else
      magnitude := remainder;
    end if;

    if magnitude >= threshold then
      if remainder < 0 then
        quotient := quotient - 1;
      elsif remainder > 0 then
        quotient := quotient + 1;
      end if;
    end if;

    return Coord(quotient);
  end to_logical_nearest;

  function to_physical_extent_ceiling
    (logical : Extent;
     scale   : Rational_Scale) return Physical_Extent
  is
    result : constant Physical_Coord :=
      to_physical_ceiling (Coord(logical), scale);
  begin
    return Physical_Extent(result);
  end to_physical_extent_ceiling;

  function checked_add
    (left  : Coord;
     right : Coord) return Coord is
  begin
    if right > 0 and then left > Coord'last - right then
      raise Constraint_Error with "Guiyom: logical edge overflow.";
    elsif right < 0 and then left < Coord'first - right then
      raise Constraint_Error with "Guiyom: logical edge overflow.";
    end if;

    return left + right;
  end checked_add;

  function checked_physical_extent
    (lower : Physical_Coord;
     upper : Physical_Coord) return Physical_Extent is
  begin
    if upper < lower then
      raise Program_Error with
        "Guiyom: outward physical edges are not ordered.";
    elsif lower < 0 and then upper > Physical_Coord'last + lower then
      raise Constraint_Error with "Guiyom: physical extent overflow.";
    end if;

    return Physical_Extent(upper - lower);
  end checked_physical_extent;

  function to_physical_rect_outward
    (logical : Rect;
     scale   : Rational_Scale) return Physical_Rect
  is
    logical_right  : Coord;
    logical_bottom : Coord;
    left   : Physical_Coord;
    top    : Physical_Coord;
    right  : Physical_Coord;
    bottom : Physical_Coord;
  begin
    if logical.width < 0 or else logical.height < 0 then
      raise Constraint_Error with
        "Guiyom: physical conversion requires non-negative rectangle extents.";
    end if;

    logical_right  := checked_add (logical.x, logical.width);
    logical_bottom := checked_add (logical.y, logical.height);

    left := to_physical_floor (logical.x, scale);
    top  := to_physical_floor (logical.y, scale);
    if logical.width = 0 then
      right := left;
    else
      right := to_physical_ceiling (logical_right, scale);
    end if;

    if logical.height = 0 then
      bottom := top;
    else
      bottom := to_physical_ceiling (logical_bottom, scale);
    end if;

    return
      (x      => left,
       y      => top,
       width  => checked_physical_extent (left, right),
       height => checked_physical_extent (top, bottom));
  end to_physical_rect_outward;

  function finite_limit (value : Extent) return Extent_Limit is
  begin
    return (kind => Finite, value => value);
  end finite_limit;

  function unbounded_limit return Extent_Limit is
  begin
    return (kind => Unbounded);
  end unbounded_limit;

  function minimum_size
    (width  : Extent;
     height : Extent) return Size_Policy is
  begin
    return
      (horizontal =>
         (minimum   => (kind => Finite_Extent, value => width),
          preferred => (kind => Unspecified_Extent),
          maximum   => (kind => Unspecified_Maximum)),
       vertical =>
         (minimum   => (kind => Finite_Extent, value => height),
          preferred => (kind => Unspecified_Extent),
          maximum   => (kind => Unspecified_Maximum)));
  end minimum_size;

  function preferred_size
    (width  : Extent;
     height : Extent) return Size_Policy is
  begin
    return
      (horizontal =>
         (minimum   => (kind => Unspecified_Extent),
          preferred => (kind => Finite_Extent, value => width),
          maximum   => (kind => Unspecified_Maximum)),
       vertical =>
         (minimum   => (kind => Unspecified_Extent),
          preferred => (kind => Finite_Extent, value => height),
          maximum   => (kind => Unspecified_Maximum)));
  end preferred_size;

  function maximum_size
    (width  : Extent;
     height : Extent) return Size_Policy is
  begin
    return
      (horizontal =>
         (minimum   => (kind => Unspecified_Extent),
          preferred => (kind => Unspecified_Extent),
          maximum   => (kind => Finite_Maximum, value => width)),
       vertical =>
         (minimum   => (kind => Unspecified_Extent),
          preferred => (kind => Unspecified_Extent),
          maximum   => (kind => Finite_Maximum, value => height)));
  end maximum_size;

  function fixed_size
    (width  : Extent;
     height : Extent) return Size_Policy is
  begin
    return
      (horizontal =>
         (minimum   => (kind => Finite_Extent, value => width),
          preferred => (kind => Finite_Extent, value => width),
          maximum   => (kind => Finite_Maximum, value => width)),
       vertical =>
         (minimum   => (kind => Finite_Extent, value => height),
          preferred => (kind => Finite_Extent, value => height),
          maximum   => (kind => Finite_Maximum, value => height)));
  end fixed_size;

  function is_valid (policy : Size_Policy) return Boolean
  is
    function axis_is_valid (axis : Axis_Size_Policy) return Boolean is
    begin
      if axis.minimum.kind = Finite_Extent and then
         axis.preferred.kind = Finite_Extent and then
         axis.minimum.value > axis.preferred.value
      then
        return False;
      end if;

      if axis.preferred.kind = Finite_Extent and then
         axis.maximum.kind = Finite_Maximum and then
         axis.preferred.value > axis.maximum.value
      then
        return False;
      end if;

      if axis.minimum.kind = Finite_Extent and then
         axis.maximum.kind = Finite_Maximum and then
         axis.minimum.value > axis.maximum.value
      then
        return False;
      end if;

      return True;
    end axis_is_valid;
  begin
    return
      axis_is_valid (policy.horizontal) and then
      axis_is_valid (policy.vertical);
  end is_valid;

  procedure validate (policy : Size_Policy) is
  begin
    if not is_valid (policy) then
      raise Constraint_Error with
        "Guiyom: size policy fields are not monotonically ordered.";
    end if;
  end validate;

  function is_valid (constraints : Measure_Constraints) return Boolean
  is
    function axis_is_valid (axis : Axis_Constraints) return Boolean is
    begin
      return
        axis.maximum.kind = Unbounded or else
        axis.minimum <= axis.maximum.value;
    end axis_is_valid;
  begin
    return
      axis_is_valid (constraints.horizontal) and then
      axis_is_valid (constraints.vertical);
  end is_valid;

  procedure validate (constraints : Measure_Constraints) is
  begin
    if not is_valid (constraints) then
      raise Constraint_Error with
        "Guiyom: measure constraint minimum exceeds finite maximum.";
    end if;
  end validate;

  function is_valid (result : Measure_Result) return Boolean is
  begin
    return
      result.minimum.width <= result.preferred.width and then
      result.minimum.height <= result.preferred.height;
  end is_valid;

  procedure validate (result : Measure_Result) is
  begin
    if not is_valid (result) then
      raise Constraint_Error with
        "Guiyom: intrinsic measure minimum exceeds preferred size.";
    end if;
  end validate;

  --------------------------------------------------------------------------
  -- Rect
  --------------------------------------------------------------------------

  function union_rect
    (a : Rect;
     b : Rect) return Rect
  is
    function is_empty (R : Rect) return Boolean is
    begin
      return R.width <= 0 or else R.height <= 0;
    end is_empty;

    x1 : Coord;
    y1 : Coord;
    x2 : Coord;
    y2 : Coord;
  begin
    if is_empty (a) then
      return b;
    end if;

    if is_empty (b) then
      return a;
    end if;

    x1 := Coord'min (a.x, b.x);
    y1 := Coord'min (a.y, b.y);

    x2 := Coord'max (a.x + a.width, b.x + b.width);

    y2 := Coord'max (a.y + a.height, b.y + b.height);

    return (X => x1, Y => y1, Width => x2 - x1, Height => y2 - y1);
  end union_rect;

end Guiyom;

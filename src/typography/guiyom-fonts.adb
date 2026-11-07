-- ============================================================================
-- guiyom-fonts.adb
-- Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;

package body Guiyom.Fonts is

  use type Interfaces.Integer_64;

  function is_valid (value : Size_Request) return Boolean is
  begin
    if not value.mode'valid then
      return False;
    end if;

    case value.mode is
      when Theme_Default =>
        return True;
      when Named =>
        return value.name'valid;
      when Numeric =>
        return value.size > 0;
    end case;
  end is_valid;

  procedure validate (value : Size_Request) is
  begin
    if not is_valid (value) then
      raise Constraint_Error with "Guiyom.Fonts: invalid size request";
    end if;
  end validate;

  function is_valid (value : Description) return Boolean is
  begin
    return
      Ada.Strings.Unbounded.length (value.family) /= 0 and then
      value.size > 0 and then
      value.weight'valid and then
      value.style'valid and then
      value.stretch'valid;
  end is_valid;

  procedure validate (value : Description) is
  begin
    if not is_valid (value) then
      raise Constraint_Error with "Guiyom.Fonts: invalid font description";
    end if;
  end validate;

  function create_description
    (family  : String;
     size    : Guiyom.Coord := Guiyom.DEFAULT_FONT_SIZE;
     weight  : Guiyom.Fonts.Weight := Normal;
     style   : Guiyom.Fonts.Style := Normal;
     stretch : Guiyom.Fonts.Stretch := Normal)
  return Description
  is
    result : constant Description :=
      (family  => Ada.Strings.Unbounded.to_unbounded_string (family),
       size    => size,
       weight  => weight,
       style   => style,
       stretch => stretch);
  begin
    validate (result);
    return result;
  end create_description;

  function scale_size
    (size  : Guiyom.Coord;
     scale : Guiyom.Rational_Scale)
  return Guiyom.Coord
  is
    value       : constant Interfaces.Integer_64 :=
      Interfaces.Integer_64(size);
    numerator   : constant Interfaces.Integer_64 := scale.numerator;
    denominator : constant Interfaces.Integer_64 :=
      Interfaces.Integer_64(scale.denominator);
    quotient    : Interfaces.Integer_64 := 0;
    remainder   : Interfaces.Integer_64 := 0;
    value_q     : Interfaces.Integer_64;
    value_r     : Interfaces.Integer_64;
    mask        : Interfaces.Integer_64 := 1;

    procedure double_partial is
      carry : Interfaces.Integer_64 := 0;
    begin
      if remainder >= denominator - remainder then
        remainder := remainder - (denominator - remainder);
        carry := 1;
      else
        remainder := remainder + remainder;
      end if;

      if quotient > (Interfaces.Integer_64'last - carry) / 2 then
        raise Constraint_Error with
          "Guiyom.Fonts: scaled font size exceeds logical range";
      end if;
      quotient := quotient * 2 + carry;
    end double_partial;

    procedure add_value is
      carry : Boolean := False;
    begin
      if value_r /= 0 and then remainder >= denominator - value_r then
        remainder := remainder - (denominator - value_r);
        carry := True;
      else
        remainder := remainder + value_r;
      end if;

      if value_q > Interfaces.Integer_64'last - quotient then
        raise Constraint_Error with
          "Guiyom.Fonts: scaled font size exceeds logical range";
      end if;
      quotient := quotient + value_q;
      if carry then
        if quotient = Interfaces.Integer_64'last then
          raise Constraint_Error with
            "Guiyom.Fonts: scaled font size exceeds logical range";
        end if;
        quotient := quotient + 1;
      end if;
    end add_value;
  begin
    if size <= 0 or else not scale.denominator'valid then
      raise Constraint_Error with "Guiyom.Fonts: invalid size transform";
    end if;
    Guiyom.validate (scale);

    value_q := value / denominator;
    value_r := value rem denominator;

    while mask <= numerator / 2 loop
      mask := mask * 2;
    end loop;

    while mask > 0 loop
      double_partial;
      if (numerator / mask) rem 2 = 1 then
        add_value;
      end if;
      mask := mask / 2;
    end loop;

    if remainder >= denominator / 2 + denominator rem 2 then
      if quotient = Interfaces.Integer_64'last then
        raise Constraint_Error with
          "Guiyom.Fonts: rounded font size exceeds logical range";
      end if;
      quotient := quotient + 1;
    end if;

    if quotient <= 0 then
      raise Constraint_Error with
        "Guiyom.Fonts: font scaling produced a non-positive size";
    end if;

    return Guiyom.Coord(quotient);
  end scale_size;

  function scale_description
    (description : Guiyom.Fonts.Description;
     scale       : Guiyom.Rational_Scale) return Guiyom.Fonts.Description
  is
    result : Guiyom.Fonts.Description := description;
  begin
    validate (description);
    result.size := scale_size (description.size, scale);
    return result;
  end scale_description;

end Guiyom.Fonts;

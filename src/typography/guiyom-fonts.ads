-- ============================================================================
-- guiyom-fonts.ads
-- Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;

package Guiyom.Fonts is
  pragma preelaborate;

  type Style is (Normal, Italic, Oblique);
  type Weight is
    (Thin,
     Extra_Light,
     Light,
     Normal,
     Medium,
     Semi_Bold,
     Bold,
     Extra_Bold,
     Black);
  type Stretch is
    (Ultra_Condensed,
     Extra_Condensed,
     Condensed,
     Semi_Condensed,
     Normal,
     Semi_Expanded,
     Expanded,
     Extra_Expanded,
     Ultra_Expanded);

  --! summary: Theme-relative logical font sizes, before Surface text scaling.
  type Semantic_Size is
    (XX_Small, X_Small, Small, Medium, Large, X_Large, XX_Large);

  type Size_Mode is (Theme_Default, Named, Numeric);

  --! summary: One retained size intent; assignment replaces the previous mode.
  --! contract: Numeric sizes are positive logical values. A named request is
  --! resolved from the observing Window Theme, never frozen to an old number.
  type Size_Request (mode : Size_Mode := Theme_Default) is record
    case mode is
      when Theme_Default =>
        null;
      when Named =>
        name : Semantic_Size;
      when Numeric =>
        size : Guiyom.Coord;
    end case;
  end record;

  function is_valid (value : Size_Request) return Boolean;
  procedure validate (value : Size_Request);

  type Description is record
    family  : Ada.Strings.Unbounded.Unbounded_String;
    size    : Guiyom.Coord := Guiyom.DEFAULT_FONT_SIZE;
    weight  : Guiyom.Fonts.Weight := Normal;
    style   : Guiyom.Fonts.Style := Normal;
    stretch : Guiyom.Fonts.Stretch := Normal;
  end record;

  function create_description
    (family  : String;
     size    : Guiyom.Coord := Guiyom.DEFAULT_FONT_SIZE;
     weight  : Guiyom.Fonts.Weight := Normal;
     style   : Guiyom.Fonts.Style := Normal;
     stretch : Guiyom.Fonts.Stretch := Normal)
  return Description;

  function is_valid (value : Description) return Boolean;
  procedure validate (value : Description);

  --! summary: Applies an exact rational scale with nearest, ties-up rounding.
  --! contract: Inputs and the result must be positive and representable.
  --! notes: Checked intermediate arithmetic; no allocation or silent clamp.
  function scale_size
    (size  : Guiyom.Coord;
     scale : Guiyom.Rational_Scale)
  return Guiyom.Coord;

  function scale_description
    (description : Guiyom.Fonts.Description;
     scale       : Guiyom.Rational_Scale) return Guiyom.Fonts.Description;

end Guiyom.Fonts;

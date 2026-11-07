-- ============================================================================
-- tests-font_values.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;
with Ada.Unchecked_Conversion;
with Clair.Test.Assertions;
with Guiyom.C;
with Guiyom.Fonts;

package body Tests.Font_Values is

  use type Ada.Strings.Unbounded.Unbounded_String;
  use type Guiyom.C.C_UInt32;
  use type Guiyom.Coord;
  use type Guiyom.Fonts.Style;
  use type Guiyom.Fonts.Stretch;
  use type Guiyom.Fonts.Weight;

  procedure test_description_preserves_neutral_semantics
    (reporter : in out Clair.Test.Reporter.Context)
  is
    value : constant Guiyom.Fonts.Description :=
      Guiyom.Fonts.create_description
        (family  => "Guiyom Test",
         size    => 17,
         weight  => Guiyom.Fonts.Black,
         style   => Guiyom.Fonts.Oblique,
         stretch => Guiyom.Fonts.Semi_Expanded);
    default_value : constant Guiyom.Fonts.Description :=
      Guiyom.Fonts.create_description ("sans-serif");
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Ada.Strings.Unbounded.to_string (value.family) = "Guiyom Test" and then
       value.size = 17 and then
       value.weight = Guiyom.Fonts.Black and then
       value.style = Guiyom.Fonts.Oblique and then
       value.stretch = Guiyom.Fonts.Semi_Expanded,
       "Font Description must preserve every backend-neutral semantic.");

    Clair.Test.Assertions.assert_true
      (reporter,
       default_value.size = Guiyom.DEFAULT_FONT_SIZE and then
       default_value.weight = Guiyom.Fonts.Normal and then
       default_value.style = Guiyom.Fonts.Normal and then
       default_value.stretch = Guiyom.Fonts.Normal,
       "Font Description defaults must remain stable and backend neutral.");
  end test_description_preserves_neutral_semantics;

  procedure test_stretch_axis_is_complete_and_ordered
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Fonts.Stretch'pos (Guiyom.Fonts.Ultra_Condensed) = 0 and then
       Guiyom.Fonts.Stretch'pos (Guiyom.Fonts.Extra_Condensed) = 1 and then
       Guiyom.Fonts.Stretch'pos (Guiyom.Fonts.Condensed) = 2 and then
       Guiyom.Fonts.Stretch'pos (Guiyom.Fonts.Semi_Condensed) = 3 and then
       Guiyom.Fonts.Stretch'pos (Guiyom.Fonts.Normal) = 4 and then
       Guiyom.Fonts.Stretch'pos (Guiyom.Fonts.Semi_Expanded) = 5 and then
       Guiyom.Fonts.Stretch'pos (Guiyom.Fonts.Expanded) = 6 and then
       Guiyom.Fonts.Stretch'pos (Guiyom.Fonts.Extra_Expanded) = 7 and then
       Guiyom.Fonts.Stretch'pos (Guiyom.Fonts.Ultra_Expanded) = 8,
       "Font Stretch must expose the complete ordered nine-step axis.");
  end test_stretch_axis_is_complete_and_ordered;

  procedure test_validation_has_one_neutral_owner
    (reporter : in out Clair.Test.Reporter.Context)
  is
    valid : constant Guiyom.Fonts.Description :=
      Guiyom.Fonts.create_description ("sans-serif", size => 14);
    empty_family : Guiyom.Fonts.Description := valid;
    zero_size    : Guiyom.Fonts.Description := valid;
    empty_rejected       : Boolean := False;
    size_rejected        : Boolean := False;
    constructor_rejected : Boolean := False;
  begin
    empty_family.family := Ada.Strings.Unbounded.Null_Unbounded_String;
    zero_size.size := 0;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Fonts.is_valid (valid) and then
       not Guiyom.Fonts.is_valid (empty_family) and then
       not Guiyom.Fonts.is_valid (zero_size),
       "Font validity must reject empty families and non-positive sizes.");

    begin
      Guiyom.Fonts.validate (empty_family);
    exception
      when Constraint_Error =>
        empty_rejected := True;
    end;

    begin
      Guiyom.Fonts.validate (zero_size);
    exception
      when Constraint_Error =>
        size_rejected := True;
    end;

    begin
      declare
        unused : constant Guiyom.Fonts.Description :=
          Guiyom.Fonts.create_description ("", size => 14);
        pragma unreferenced (unused);
      begin
        null;
      end;
    exception
      when Constraint_Error =>
        constructor_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       empty_rejected and then size_rejected and then constructor_rejected,
       "Font validation and construction must fail closed at one owner.");
  end test_validation_has_one_neutral_owner;

  procedure test_scale_preserves_non_size_semantics
    (reporter : in out Clair.Test.Reporter.Context)
  is
    source : constant Guiyom.Fonts.Description :=
      Guiyom.Fonts.create_description
        (family  => "serif",
         size    => 14,
         weight  => Guiyom.Fonts.Bold,
         style   => Guiyom.Fonts.Italic,
         stretch => Guiyom.Fonts.Extra_Condensed);
    scaled : constant Guiyom.Fonts.Description :=
      Guiyom.Fonts.scale_description
        (source, (numerator => 3, denominator => 2));
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       scaled.size = 21 and then
       scaled.family = source.family and then
       scaled.weight = source.weight and then
       scaled.style = source.style and then
       scaled.stretch = source.stretch,
       "Font scaling must change only size and preserve semantic identity.");
  end test_scale_preserves_non_size_semantics;

  function c_weight_for
    (value : Guiyom.Fonts.Weight) return Guiyom.C.C_Font_Weight is
  begin
    case value is
      when Guiyom.Fonts.Thin =>
        return Guiyom.C.C_FONT_WEIGHT_THIN;
      when Guiyom.Fonts.Extra_Light =>
        return Guiyom.C.C_FONT_WEIGHT_EXTRA_LIGHT;
      when Guiyom.Fonts.Light =>
        return Guiyom.C.C_FONT_WEIGHT_LIGHT;
      when Guiyom.Fonts.Normal =>
        return Guiyom.C.C_FONT_WEIGHT_NORMAL;
      when Guiyom.Fonts.Medium =>
        return Guiyom.C.C_FONT_WEIGHT_MEDIUM;
      when Guiyom.Fonts.Semi_Bold =>
        return Guiyom.C.C_FONT_WEIGHT_SEMI_BOLD;
      when Guiyom.Fonts.Bold =>
        return Guiyom.C.C_FONT_WEIGHT_BOLD;
      when Guiyom.Fonts.Extra_Bold =>
        return Guiyom.C.C_FONT_WEIGHT_EXTRA_BOLD;
      when Guiyom.Fonts.Black =>
        return Guiyom.C.C_FONT_WEIGHT_BLACK;
    end case;
  end c_weight_for;

  function c_style_for
    (value : Guiyom.Fonts.Style) return Guiyom.C.C_Font_Style is
  begin
    case value is
      when Guiyom.Fonts.Normal =>
        return Guiyom.C.C_FONT_STYLE_NORMAL;
      when Guiyom.Fonts.Italic =>
        return Guiyom.C.C_FONT_STYLE_ITALIC;
      when Guiyom.Fonts.Oblique =>
        return Guiyom.C.C_FONT_STYLE_OBLIQUE;
    end case;
  end c_style_for;

  function c_stretch_for
    (value : Guiyom.Fonts.Stretch) return Guiyom.C.C_Font_Stretch is
  begin
    case value is
      when Guiyom.Fonts.Ultra_Condensed =>
        return Guiyom.C.C_FONT_STRETCH_ULTRA_CONDENSED;
      when Guiyom.Fonts.Extra_Condensed =>
        return Guiyom.C.C_FONT_STRETCH_EXTRA_CONDENSED;
      when Guiyom.Fonts.Condensed =>
        return Guiyom.C.C_FONT_STRETCH_CONDENSED;
      when Guiyom.Fonts.Semi_Condensed =>
        return Guiyom.C.C_FONT_STRETCH_SEMI_CONDENSED;
      when Guiyom.Fonts.Normal =>
        return Guiyom.C.C_FONT_STRETCH_NORMAL;
      when Guiyom.Fonts.Semi_Expanded =>
        return Guiyom.C.C_FONT_STRETCH_SEMI_EXPANDED;
      when Guiyom.Fonts.Expanded =>
        return Guiyom.C.C_FONT_STRETCH_EXPANDED;
      when Guiyom.Fonts.Extra_Expanded =>
        return Guiyom.C.C_FONT_STRETCH_EXTRA_EXPANDED;
      when Guiyom.Fonts.Ultra_Expanded =>
        return Guiyom.C.C_FONT_STRETCH_ULTRA_EXPANDED;
    end case;
  end c_stretch_for;

  function expected_c_weight
    (value : Guiyom.Fonts.Weight) return Guiyom.C.C_Font_Weight is
  begin
    case value is
      when Guiyom.Fonts.Thin => return 100;
      when Guiyom.Fonts.Extra_Light => return 200;
      when Guiyom.Fonts.Light => return 300;
      when Guiyom.Fonts.Normal => return 400;
      when Guiyom.Fonts.Medium => return 500;
      when Guiyom.Fonts.Semi_Bold => return 600;
      when Guiyom.Fonts.Bold => return 700;
      when Guiyom.Fonts.Extra_Bold => return 800;
      when Guiyom.Fonts.Black => return 900;
    end case;
  end expected_c_weight;

  function expected_c_style
    (value : Guiyom.Fonts.Style) return Guiyom.C.C_Font_Style is
  begin
    case value is
      when Guiyom.Fonts.Normal => return 0;
      when Guiyom.Fonts.Italic => return 1;
      when Guiyom.Fonts.Oblique => return 2;
    end case;
  end expected_c_style;

  function expected_c_stretch
    (value : Guiyom.Fonts.Stretch) return Guiyom.C.C_Font_Stretch is
  begin
    case value is
      when Guiyom.Fonts.Ultra_Condensed => return 1;
      when Guiyom.Fonts.Extra_Condensed => return 2;
      when Guiyom.Fonts.Condensed => return 3;
      when Guiyom.Fonts.Semi_Condensed => return 4;
      when Guiyom.Fonts.Normal => return 5;
      when Guiyom.Fonts.Semi_Expanded => return 6;
      when Guiyom.Fonts.Expanded => return 7;
      when Guiyom.Fonts.Extra_Expanded => return 8;
      when Guiyom.Fonts.Ultra_Expanded => return 9;
    end case;
  end expected_c_stretch;

  procedure test_c_contract_matches_neutral_semantics
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    for value in Guiyom.Fonts.Weight loop
      Clair.Test.Assertions.assert_true
        (reporter,
         c_weight_for (value) = expected_c_weight (value),
         "C Font Weight must map each neutral weight to its OpenType anchor.");
    end loop;

    for value in Guiyom.Fonts.Style loop
      Clair.Test.Assertions.assert_true
        (reporter,
         c_style_for (value) = expected_c_style (value),
         "C Font Style must map each neutral style to its fixed tag.");
    end loop;

    for value in Guiyom.Fonts.Stretch loop
      Clair.Test.Assertions.assert_true
        (reporter,
         c_stretch_for (value) = expected_c_stretch (value),
         "C Font Stretch must map each neutral stretch to usWidthClass.");
    end loop;
  end test_c_contract_matches_neutral_semantics;

  procedure test_size_requests_and_scalar_transform
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Fonts.Size_Request;
    type Raw_Name is mod 2 ** Guiyom.Fonts.Semantic_Size'size;
    for Raw_Name'size use Guiyom.Fonts.Semantic_Size'size;
    function invalid_name is new Ada.Unchecked_Conversion
      (Raw_Name, Guiyom.Fonts.Semantic_Size);
    request : Guiyom.Fonts.Size_Request;
    invalid : Guiyom.Fonts.Size_Request :=
      (mode => Guiyom.Fonts.Numeric, size => 0);
    rejected : Boolean := False;
    result : Guiyom.Coord := 0;
  begin
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Fonts.is_valid (request),
       "The default size request must be valid without a payload.");
    for name in Guiyom.Fonts.Semantic_Size loop
      request := (mode => Guiyom.Fonts.Named, name => name);
      Clair.Test.Assertions.assert_true
        (reporter, Guiyom.Fonts.is_valid (request) and then
         request = (mode => Guiyom.Fonts.Named, name => name),
         "A named size request must preserve its original name.");
    end loop;
    request := (mode => Guiyom.Fonts.Numeric, size => Guiyom.Coord'last);
    Guiyom.Fonts.validate (request);
    Clair.Test.Assertions.assert_true
      (reporter, request.size = Guiyom.Coord'last and then
       not Guiyom.Fonts.is_valid (invalid),
       "Numeric size intent must preserve range and reject zero.");
    invalid.size := -1;
    begin
      Guiyom.Fonts.validate (invalid);
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected,
       "Negative numeric intent must fail closed.");

    invalid := (mode => Guiyom.Fonts.Named, name => invalid_name (7));
    rejected := False;
    begin
      Guiyom.Fonts.validate (invalid);
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected and then not Guiyom.Fonts.is_valid (invalid),
       "An invalid named-size representation must not become Medium.");

    result := Guiyom.Fonts.scale_size
      (Guiyom.Coord'last,
       (numerator => Guiyom.Positive_64'last,
        denominator => Guiyom.Positive_64'last));
    Clair.Test.Assertions.assert_true
      (reporter, result = Guiyom.Coord'last and then
       Guiyom.Fonts.scale_size (1, (1, 2)) = 1 and then
       Guiyom.Fonts.scale_size (20, (7, 8)) = 18,
       "Scalar scaling must avoid intermediate overflow and round ties up.");

    for failure_case in 1 .. 4 loop
      rejected := False;
      begin
        case failure_case is
          when 1 =>
            result := Guiyom.Fonts.scale_size (0, Guiyom.UNIT_SCALE);
          when 2 =>
            result := Guiyom.Fonts.scale_size (14, (0, 1));
          when 3 =>
            result := Guiyom.Fonts.scale_size (1, (1, 3));
          when 4 =>
            result := Guiyom.Fonts.scale_size (Guiyom.Coord'last, (2, 1));
        end case;
      exception
        when Constraint_Error =>
          rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected,
         "Invalid, zero-result and overflowing transforms must be rejected.");
    end loop;
  end test_size_requests_and_scalar_transform;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Font size requests and scalar transform",
       test_size_requests_and_scalar_transform'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Font Description preserves neutral semantics",
       test_description_preserves_neutral_semantics'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Font Stretch axis is complete and ordered",
       test_stretch_axis_is_complete_and_ordered'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Font validation has one neutral owner",
       test_validation_has_one_neutral_owner'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Font scaling preserves non-size semantics",
       test_scale_preserves_non_size_semantics'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "C Font semantic contract matches neutral Fonts",
       test_c_contract_matches_neutral_semantics'access);
  end run;

end Tests.Font_Values;

-- ============================================================================
-- tests-hidpi_geometry.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Fonts;
with Clair.Test.Assertions;
with Interfaces;
with Guiyom;

package body Tests.HiDPI_Geometry is

  use type Interfaces.Integer_64;
  use type Guiyom.Coord;
  use type Guiyom.Physical_Coord;
  use type Guiyom.Physical_Rect;
  use type Guiyom.Fonts.Description;

  procedure test_scale_validation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    zero_rejected     : Boolean := False;
    negative_rejected : Boolean := False;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.is_valid (Guiyom.UNIT_SCALE) and then
       Guiyom.is_valid
         (Guiyom.Rational_Scale'(numerator => 3, denominator => 2)) and then
       not Guiyom.is_valid
         (Guiyom.Rational_Scale'(numerator => 0, denominator => 1)) and then
       not Guiyom.is_valid
         (Guiyom.Rational_Scale'(numerator => -1, denominator => 1)),
       "Display scales must have a positive numerator and denominator.");

    begin
      Guiyom.validate
        (Guiyom.Rational_Scale'(numerator => 0, denominator => 1));
    exception
      when Constraint_Error =>
        zero_rejected := True;
    end;

    begin
      Guiyom.validate
        (Guiyom.Rational_Scale'(numerator => -1, denominator => 1));
    exception
      when Constraint_Error =>
        negative_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       zero_rejected and then negative_rejected,
       "Invalid display scales must be rejected before conversion.");
  end test_scale_validation;

  procedure test_fractional_rounding
    (reporter : in out Clair.Test.Reporter.Context)
  is
    three_halves : constant Guiyom.Rational_Scale :=
      (numerator => 3, denominator => 2);
    one_half : constant Guiyom.Rational_Scale :=
      (numerator => 1, denominator => 2);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.to_physical_floor (1, three_halves) = 1 and then
       Guiyom.to_physical_ceiling (1, three_halves) = 2 and then
       Guiyom.to_physical_nearest (1, three_halves) = 2 and then
       Guiyom.to_physical_floor (-1, three_halves) = -2 and then
       Guiyom.to_physical_ceiling (-1, three_halves) = -1 and then
       Guiyom.to_physical_nearest (-1, three_halves) = -2,
       "Fractional conversion must distinguish floor, ceiling, and nearest.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.to_physical_nearest (1, one_half) = 1 and then
       Guiyom.to_physical_nearest (-1, one_half) = -1,
       "Nearest conversion must round exact halves away from zero.");
  end test_fractional_rounding;

  procedure test_inverse_fractional_rounding
    (reporter : in out Clair.Test.Reporter.Context)
  is
    three_halves : constant Guiyom.Rational_Scale :=
      (numerator => 3, denominator => 2);
    double_scale : constant Guiyom.Rational_Scale :=
      (numerator => 2, denominator => 1);
    overflow_rejected : Boolean := False;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.to_logical_nearest (1, three_halves) = 1 and then
       Guiyom.to_logical_nearest (2, three_halves) = 1 and then
       Guiyom.to_logical_nearest (-1, three_halves) = -1 and then
       Guiyom.to_logical_nearest (-2, three_halves) = -1 and then
       Guiyom.to_logical_nearest (1, double_scale) = 1 and then
       Guiyom.to_logical_nearest (-1, double_scale) = -1,
       "Physical observations must use checked nearest logical rounding.");

    begin
      declare
        unused : constant Guiyom.Coord :=
          Guiyom.to_logical_nearest
            (Guiyom.Physical_Coord'last,
             Guiyom.Rational_Scale'
               (numerator => 1, denominator => 2));
        pragma unreferenced (unused);
      begin
        null;
      end;
    exception
      when Constraint_Error =>
        overflow_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       overflow_rejected,
       "Physical-to-logical multiplication overflow must be rejected.");
  end test_inverse_fractional_rounding;

  procedure test_text_font_scale_rounding_and_extremes
    (reporter : in out Clair.Test.Reporter.Context)
  is
    source : constant Guiyom.Fonts.Description :=
      Guiyom.Fonts.create_description
        ("sans-serif",
         size   => 14,
         weight  => Guiyom.Fonts.Bold,
         style   => Guiyom.Fonts.Italic,
         stretch => Guiyom.Fonts.Semi_Expanded);
    scaled : constant Guiyom.Fonts.Description :=
      Guiyom.Fonts.scale_description
        (source, (numerator => 3, denominator => 2));
    rounded : constant Guiyom.Fonts.Description :=
      Guiyom.Fonts.scale_description
        (source, (numerator => 5, denominator => 4));
    extreme_identity : constant Guiyom.Fonts.Description :=
      Guiyom.Fonts.scale_description
        (source,
         (numerator   => Interfaces.Integer_64'last,
          denominator => Interfaces.Integer_64'last));
    overflow_rejected : Boolean := False;
    zero_rejected     : Boolean := False;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       scaled = Guiyom.Fonts.create_description
         ("sans-serif",
          size   => 21,
          weight  => Guiyom.Fonts.Bold,
          style   => Guiyom.Fonts.Italic,
          stretch => Guiyom.Fonts.Semi_Expanded) and then
       rounded.size = 18 and then
       extreme_identity = source,
       "Text scale must use exact nearest logical font-size arithmetic.");

    begin
      declare
        unused : constant Guiyom.Fonts.Description :=
          Guiyom.Fonts.scale_description
            (Guiyom.Fonts.create_description
               ("sans-serif", size => Guiyom.Coord'last),
             (numerator => 2, denominator => 1));
        pragma unreferenced (unused);
      begin
        null;
      end;
    exception
      when Constraint_Error =>
        overflow_rejected := True;
    end;

    begin
      declare
        unused : constant Guiyom.Fonts.Description :=
          Guiyom.Fonts.scale_description
            (source,
             (numerator => 1, denominator => Interfaces.Integer_64'last));
        pragma unreferenced (unused);
      begin
        null;
      end;
    exception
      when Constraint_Error =>
        zero_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       overflow_rejected and then zero_rejected,
       "Unrepresentable or non-positive scaled fonts must fail closed.");
  end test_text_font_scale_rounding_and_extremes;

  procedure test_extent_and_outward_rectangle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    three_halves : constant Guiyom.Rational_Scale :=
      (numerator => 3, denominator => 2);
    result : constant Guiyom.Physical_Rect :=
      Guiyom.to_physical_rect_outward
        ((x => -1, y => -1, width => 2, height => 2), three_halves);
    empty : constant Guiyom.Physical_Rect :=
      Guiyom.to_physical_rect_outward
        ((x => 1, y => 1, width => 0, height => 0), three_halves);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.to_physical_extent_ceiling (0, three_halves) = 0 and then
       Guiyom.to_physical_extent_ceiling (1, three_halves) = 2,
       "Physical extents must use coverage-preserving ceiling.");

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Physical_Rect'
         (x => -2, y => -2, width => 4, height => 4) and then
       empty = Guiyom.Physical_Rect'
         (x => 1, y => 1, width => 0, height => 0),
       "Rectangle conversion must round edges outward without expanding " &
       "empties.");
  end test_extent_and_outward_rectangle;

  procedure test_invalid_rectangles_and_overflow
    (reporter : in out Clair.Test.Reporter.Context)
  is
    negative_width_rejected : Boolean := False;
    edge_overflow_rejected  : Boolean := False;
    scale_overflow_rejected : Boolean := False;
  begin
    begin
      declare
        unused : constant Guiyom.Physical_Rect :=
          Guiyom.to_physical_rect_outward
            ((x => 0, y => 0, width => -1, height => 1),
             Guiyom.UNIT_SCALE);
        pragma unreferenced (unused);
      begin
        null;
      end;
    exception
      when Constraint_Error =>
        negative_width_rejected := True;
    end;

    begin
      declare
        unused : constant Guiyom.Physical_Rect :=
          Guiyom.to_physical_rect_outward
            ((x      => Guiyom.Coord'last,
              y      => 0,
              width  => 1,
              height => 1),
             Guiyom.UNIT_SCALE);
        pragma unreferenced (unused);
      begin
        null;
      end;
    exception
      when Constraint_Error =>
        edge_overflow_rejected := True;
    end;

    begin
      declare
        unused : constant Guiyom.Physical_Coord :=
          Guiyom.to_physical_ceiling
            (Guiyom.Coord'last,
             Guiyom.Rational_Scale'
               (numerator => 2, denominator => 1));
        pragma unreferenced (unused);
      begin
        null;
      end;
    exception
      when Constraint_Error =>
        scale_overflow_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       negative_width_rejected and then
       edge_overflow_rejected and then
       scale_overflow_rejected,
       "Invalid extents and overflowing conversions must fail without " &
       "saturation.");
  end test_invalid_rectangles_and_overflow;

  procedure test_extreme_identity_values
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.to_physical_floor
         (Guiyom.Coord'first, Guiyom.UNIT_SCALE) =
           Guiyom.Physical_Coord'first and then
       Guiyom.to_physical_ceiling
         (Guiyom.Coord'last, Guiyom.UNIT_SCALE) =
           Guiyom.Physical_Coord'last and then
       Guiyom.to_logical_nearest
         (Guiyom.Physical_Coord'first, Guiyom.UNIT_SCALE) =
           Guiyom.Coord'first and then
       Guiyom.to_logical_nearest
         (Guiyom.Physical_Coord'last, Guiyom.UNIT_SCALE) =
           Guiyom.Coord'last,
       "Identity scaling must preserve the complete 64-bit coordinate range.");
  end test_extreme_identity_values;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "HiDPI scale validation", test_scale_validation'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "HiDPI fractional rounding", test_fractional_rounding'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "HiDPI text font scale rounding and extreme values",
       test_text_font_scale_rounding_and_extremes'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "HiDPI inverse fractional rounding",
       test_inverse_fractional_rounding'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "HiDPI outward rectangle conversion",
       test_extent_and_outward_rectangle'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "HiDPI invalid geometry and overflow",
       test_invalid_rectangles_and_overflow'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "HiDPI extreme identity values",
       test_extreme_identity_values'access);
  end run;

end Tests.HiDPI_Geometry;

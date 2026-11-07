-- ============================================================================
-- tests-measure_types.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom;
with Guiyom.Widget;

package body Tests.Measure_Types is

  use type Guiyom.Limit_Kind;
  use type Guiyom.Coord;
  use type Guiyom.Measure_Result;
  use type Guiyom.Rect;
  use type Guiyom.Size_Policy;
  use type Guiyom.Optional_Extent_Kind;
  use type Guiyom.Policy_Maximum_Kind;

  type Probe is new Guiyom.Widget.Object with record
    intrinsic : Guiyom.Measure_Result :=
      (minimum   => (width => 0, height => 0),
       preferred => (width => 0, height => 0));
    observed_geometry : Guiyom.Rect := (0, 0, 0, 0);
    arrange_calls     : Natural := 0;
    fail_arrange      : Boolean := False;
  end record;

  overriding procedure on_arrange
    (self           : in out Probe;
     allocated_rect : Guiyom.Rect);

  overriding function on_measure
    (self        : in out Probe;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    pragma unreferenced (constraints);
  begin
    return self.intrinsic;
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Probe;
     allocated_rect : Guiyom.Rect)
  is
    pragma unreferenced (allocated_rect);
  begin
    self.observed_geometry := self.get_geometry;
    self.arrange_calls     := self.arrange_calls + 1;

    if self.fail_arrange then
      raise Program_Error with "intentional arrange failure";
    end if;
  end on_arrange;

  UNBOUNDED_CONSTRAINTS : constant Guiyom.Measure_Constraints :=
    (horizontal =>
       (minimum => 0, maximum => Guiyom.unbounded_limit),
     vertical =>
       (minimum => 0, maximum => Guiyom.unbounded_limit));

  procedure test_explicit_limits (reporter : in out Clair.Test.Reporter.Context)
  is
    zero_limit : constant Guiyom.Extent_Limit := Guiyom.finite_limit (0);
    no_limit   : constant Guiyom.Extent_Limit := Guiyom.unbounded_limit;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       zero_limit.kind = Guiyom.Finite and then zero_limit.value = 0,
       "Zero must remain a finite measure maximum.");

    Clair.Test.Assertions.assert_true
      (reporter,
       no_limit.kind = Guiyom.Unbounded,
       "Unbounded maximum must use explicit state.");
  end test_explicit_limits;

  procedure test_constraint_validation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    valid_constraints : constant Guiyom.Measure_Constraints :=
      (horizontal =>
         (minimum => 0, maximum => Guiyom.finite_limit (0)),
       vertical =>
         (minimum => 7, maximum => Guiyom.unbounded_limit));
    invalid_constraints : constant Guiyom.Measure_Constraints :=
      (horizontal =>
         (minimum => 8, maximum => Guiyom.finite_limit (7)),
       vertical =>
         (minimum => 0, maximum => Guiyom.unbounded_limit));
    rejected : Boolean := False;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.is_valid (valid_constraints),
       "Finite zero and explicit unbounded constraints must be valid.");

    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.is_valid (invalid_constraints),
       "Minimum above a finite maximum must be invalid.");

    begin
      Guiyom.validate (invalid_constraints);
    exception
      when Constraint_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected,
       "Invalid measure constraints must be rejected synchronously.");
  end test_constraint_validation;

  procedure test_measure_result_validation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    valid_result : constant Guiyom.Measure_Result :=
      (minimum   => (width => 3, height => 4),
       preferred => (width => 5, height => 6));
    invalid_result : constant Guiyom.Measure_Result :=
      (minimum   => (width => 6, height => 4),
       preferred => (width => 5, height => 6));
    rejected : Boolean := False;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.is_valid (valid_result),
       "Measure minimum below preferred must be valid.");

    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.is_valid (invalid_result),
       "Measure minimum above preferred must be invalid.");

    begin
      Guiyom.validate (invalid_result);
    exception
      when Constraint_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected,
       "Invalid intrinsic measure results must be rejected synchronously.");
  end test_measure_result_validation;

  procedure test_measure_composition
    (reporter : in out Clair.Test.Reporter.Context)
  is
    measurement_probe : Probe;
    constraints : constant Guiyom.Measure_Constraints :=
      (horizontal =>
         (minimum => 15, maximum => Guiyom.finite_limit (25)),
       vertical =>
         (minimum => 50, maximum => Guiyom.unbounded_limit));
    result : Guiyom.Measure_Result;
  begin
    measurement_probe.intrinsic :=
      (minimum   => (width => 10, height => 20),
       preferred => (width => 30, height => 40));

    measurement_probe.measure (constraints);
    result := measurement_probe.get_measure_result;

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Measure_Result'
         (minimum   => (width => 15, height => 50),
          preferred => (width => 25, height => 50)),
       "Parent constraints must compose after intrinsic measurement.");
  end test_measure_composition;

  procedure test_invalid_measure_preserves_state
    (reporter : in out Clair.Test.Reporter.Context)
  is
    measurement_probe : Probe;
    constraints : constant Guiyom.Measure_Constraints :=
      (horizontal =>
         (minimum => 0, maximum => Guiyom.unbounded_limit),
       vertical =>
         (minimum => 0, maximum => Guiyom.unbounded_limit));
    before   : Guiyom.Measure_Result;
    rejected : Boolean := False;
  begin
    measurement_probe.intrinsic :=
      (minimum   => (width => 1, height => 2),
       preferred => (width => 3, height => 4));
    measurement_probe.measure (constraints);
    before := measurement_probe.get_measure_result;

    measurement_probe.intrinsic :=
      (minimum   => (width => 9, height => 2),
       preferred => (width => 3, height => 4));

    begin
      measurement_probe.measure (constraints);
    exception
      when Constraint_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected,
       "Invalid intrinsic measurement must be rejected.");
    Clair.Test.Assertions.assert_true
      (reporter,
       measurement_probe.get_measure_result = before,
       "Rejected measurement must preserve the previous stored result.");
  end test_invalid_measure_preserves_state;

  procedure test_size_policy_default_and_clear
    (reporter : in out Clair.Test.Reporter.Context)
  is
    policy_probe : Probe;
    intrinsic : constant Guiyom.Measure_Result :=
      (minimum   => (width => 10, height => 20),
       preferred => (width => 30, height => 40));
  begin
    policy_probe.intrinsic := intrinsic;

    Clair.Test.Assertions.assert_true
      (reporter,
       policy_probe.get_size_policy = Guiyom.DEFAULT_SIZE_POLICY,
       "A new Widget must start with a fully unspecified size policy.");

    policy_probe.measure (UNBOUNDED_CONSTRAINTS);
    Clair.Test.Assertions.assert_true
      (reporter,
       policy_probe.get_measure_result = intrinsic,
       "The default size policy must preserve intrinsic measurement.");

    policy_probe.set_size_policy (Guiyom.fixed_size (15, 25));
    policy_probe.clear_size_policy;

    Clair.Test.Assertions.assert_true
      (reporter,
       policy_probe.get_size_policy = Guiyom.DEFAULT_SIZE_POLICY,
       "Clearing a size policy must restore the default snapshot.");

    policy_probe.measure (UNBOUNDED_CONSTRAINTS);
    Clair.Test.Assertions.assert_true
      (reporter,
       policy_probe.get_measure_result = intrinsic,
       "A cleared size policy must restore intrinsic measurement.");
  end test_size_policy_default_and_clear;

  procedure test_size_policy_validation_and_rollback
    (reporter : in out Clair.Test.Reporter.Context)
  is
    policy_probe : Probe;
    valid_policy : constant Guiyom.Size_Policy :=
      (horizontal =>
         (minimum   => (kind => Guiyom.Finite_Extent, value => 10),
          preferred => (kind => Guiyom.Unspecified_Extent),
          maximum   => (kind => Guiyom.Finite_Maximum, value => 20)),
       vertical =>
         (minimum   => (kind => Guiyom.Finite_Extent, value => 0),
          preferred => (kind => Guiyom.Finite_Extent, value => 0),
          maximum   => (kind => Guiyom.Unbounded_Maximum)));
    invalid_min_pref : constant Guiyom.Size_Policy :=
      (horizontal =>
         (minimum   => (kind => Guiyom.Finite_Extent, value => 20),
          preferred => (kind => Guiyom.Finite_Extent, value => 10),
          maximum   => (kind => Guiyom.Unspecified_Maximum)),
       vertical => Guiyom.DEFAULT_SIZE_POLICY.vertical);
    invalid_pref_max : constant Guiyom.Size_Policy :=
      (horizontal =>
         (minimum   => (kind => Guiyom.Unspecified_Extent),
          preferred => (kind => Guiyom.Finite_Extent, value => 20),
          maximum   => (kind => Guiyom.Finite_Maximum, value => 10)),
       vertical => Guiyom.DEFAULT_SIZE_POLICY.vertical);
    invalid_min_max : constant Guiyom.Size_Policy :=
      (horizontal =>
         (minimum   => (kind => Guiyom.Finite_Extent, value => 30),
          preferred => (kind => Guiyom.Unspecified_Extent),
          maximum   => (kind => Guiyom.Finite_Maximum, value => 20)),
       vertical => Guiyom.DEFAULT_SIZE_POLICY.vertical);
    before_policy : Guiyom.Size_Policy;
    before_result : Guiyom.Measure_Result;
    rejected      : Boolean := False;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.is_valid (valid_policy) and then
       Guiyom.is_valid (Guiyom.fixed_size (0, 0)),
       "Finite zero and omitted preferred fields must be valid policy states.");
    Clair.Test.Assertions.assert_true
      (reporter,
       valid_policy.vertical.maximum.kind = Guiyom.Unbounded_Maximum,
       "An explicit unbounded policy maximum must remain a distinct state.");
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.is_valid (invalid_min_pref) and then
       not Guiyom.is_valid (invalid_pref_max) and then
       not Guiyom.is_valid (invalid_min_max),
       "Every explicitly ordered policy pair must be monotonic.");

    policy_probe.intrinsic :=
      (minimum   => (width => 1, height => 2),
       preferred => (width => 3, height => 4));
    policy_probe.set_size_policy (valid_policy);
    policy_probe.measure (UNBOUNDED_CONSTRAINTS);
    before_policy := policy_probe.get_size_policy;
    before_result := policy_probe.get_measure_result;

    Clair.Test.Assertions.assert_true
      (reporter,
       before_policy = valid_policy,
       "The size policy getter must return the complete stored snapshot.");

    begin
      policy_probe.set_size_policy (invalid_min_max);
    exception
      when Constraint_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter, rejected, "Invalid size policy must be rejected.");
    Clair.Test.Assertions.assert_true
      (reporter,
       policy_probe.get_size_policy = before_policy,
       "Rejected policy validation must preserve the stored policy.");
    Clair.Test.Assertions.assert_true
      (reporter,
       policy_probe.get_measure_result = before_result,
       "Rejected policy validation must preserve the stored measure result.");
  end test_size_policy_validation_and_rollback;

  procedure test_size_policy_measure_composition
    (reporter : in out Clair.Test.Reporter.Context)
  is
    policy_probe : Probe;
    one_axis : constant Guiyom.Size_Policy :=
      (horizontal =>
         (minimum   => (kind => Guiyom.Unspecified_Extent),
          preferred => (kind => Guiyom.Finite_Extent, value => 25),
          maximum   => (kind => Guiyom.Unspecified_Maximum)),
       vertical => Guiyom.DEFAULT_SIZE_POLICY.vertical);
    explicit_unbounded : constant Guiyom.Size_Policy :=
      (horizontal =>
         (minimum   => (kind => Guiyom.Unspecified_Extent),
          preferred => (kind => Guiyom.Unspecified_Extent),
          maximum   => (kind => Guiyom.Unbounded_Maximum)),
       vertical =>
         (minimum   => (kind => Guiyom.Unspecified_Extent),
          preferred => (kind => Guiyom.Unspecified_Extent),
          maximum   => (kind => Guiyom.Unbounded_Maximum)));
  begin
    policy_probe.intrinsic :=
      (minimum   => (width => 10, height => 20),
       preferred => (width => 50, height => 60));

    policy_probe.set_size_policy (Guiyom.minimum_size (20, 30));
    policy_probe.measure (UNBOUNDED_CONSTRAINTS);
    Clair.Test.Assertions.assert_true
      (reporter,
       policy_probe.get_measure_result = Guiyom.Measure_Result'
         (minimum   => (width => 20, height => 30),
          preferred => (width => 50, height => 60)),
       "Policy minimum must floor intrinsic minimum without lowering " &
       "preferred.");

    policy_probe.set_size_policy (Guiyom.minimum_size (70, 80));
    policy_probe.measure (UNBOUNDED_CONSTRAINTS);
    Clair.Test.Assertions.assert_true
      (reporter,
       policy_probe.get_measure_result = Guiyom.Measure_Result'
         (minimum   => (width => 70, height => 80),
          preferred => (width => 70, height => 80)),
       "Policy minimum above intrinsic preferred must raise both fields.");

    policy_probe.set_size_policy (Guiyom.preferred_size (70, 40));
    policy_probe.measure (UNBOUNDED_CONSTRAINTS);
    Clair.Test.Assertions.assert_true
      (reporter,
       policy_probe.get_measure_result = Guiyom.Measure_Result'
         (minimum   => (width => 10, height => 20),
          preferred => (width => 70, height => 40)),
       "Finite policy preferred values must replace intrinsic preferred " &
       "values.");

    policy_probe.set_size_policy (Guiyom.maximum_size (30, 45));
    policy_probe.measure (UNBOUNDED_CONSTRAINTS);
    Clair.Test.Assertions.assert_true
      (reporter,
       policy_probe.get_measure_result = Guiyom.Measure_Result'
         (minimum   => (width => 10, height => 20),
          preferred => (width => 30, height => 45)),
       "Finite policy maximum must cap the composed measurement.");

    policy_probe.set_size_policy (one_axis);
    policy_probe.measure (UNBOUNDED_CONSTRAINTS);
    Clair.Test.Assertions.assert_true
      (reporter,
       policy_probe.get_measure_result = Guiyom.Measure_Result'
         (minimum   => (width => 10, height => 20),
          preferred => (width => 25, height => 60)),
       "An unspecified axis must preserve its intrinsic result.");

    policy_probe.set_size_policy (explicit_unbounded);
    policy_probe.measure (UNBOUNDED_CONSTRAINTS);
    Clair.Test.Assertions.assert_true
      (reporter,
       policy_probe.get_measure_result = policy_probe.intrinsic,
       "Explicit unbounded maxima must apply no finite policy cap.");
  end test_size_policy_measure_composition;

  procedure test_size_policy_parent_conflicts_and_fixed
    (reporter : in out Clair.Test.Reporter.Context)
  is
    policy_probe : Probe;
    parent_minimum : constant Guiyom.Measure_Constraints :=
      (horizontal =>
         (minimum => 50, maximum => Guiyom.unbounded_limit),
       vertical =>
         (minimum => 60, maximum => Guiyom.unbounded_limit));
    parent_maximum : constant Guiyom.Measure_Constraints :=
      (horizontal =>
         (minimum => 0, maximum => Guiyom.finite_limit (20)),
       vertical =>
         (minimum => 0, maximum => Guiyom.finite_limit (25)));
    stronger_than_fixed : constant Guiyom.Measure_Constraints :=
      (horizontal =>
         (minimum => 20, maximum => Guiyom.unbounded_limit),
       vertical =>
         (minimum => 0, maximum => Guiyom.finite_limit (20)));
    fixed_policy : constant Guiyom.Size_Policy :=
      Guiyom.fixed_size (15, 25);
  begin
    policy_probe.intrinsic :=
      (minimum   => (width => 10, height => 20),
       preferred => (width => 30, height => 40));

    policy_probe.set_size_policy (Guiyom.maximum_size (25, 35));
    policy_probe.measure (parent_minimum);
    Clair.Test.Assertions.assert_true
      (reporter,
       policy_probe.get_measure_result = Guiyom.Measure_Result'
         (minimum   => (width => 50, height => 60),
          preferred => (width => 50, height => 60)),
       "Parent minimum must override a smaller finite policy maximum.");

    policy_probe.set_size_policy (Guiyom.minimum_size (40, 50));
    policy_probe.measure (parent_maximum);
    Clair.Test.Assertions.assert_true
      (reporter,
       policy_probe.get_measure_result = Guiyom.Measure_Result'
         (minimum   => (width => 20, height => 25),
          preferred => (width => 20, height => 25)),
       "Parent maximum must override a larger finite policy minimum.");

    Clair.Test.Assertions.assert_true
      (reporter,
       fixed_policy = Guiyom.Size_Policy'
         (horizontal =>
            (minimum   => (kind => Guiyom.Finite_Extent, value => 15),
             preferred => (kind => Guiyom.Finite_Extent, value => 15),
             maximum   => (kind => Guiyom.Finite_Maximum, value => 15)),
          vertical =>
            (minimum   => (kind => Guiyom.Finite_Extent, value => 25),
             preferred => (kind => Guiyom.Finite_Extent, value => 25),
             maximum   => (kind => Guiyom.Finite_Maximum, value => 25))),
       "Fixed size must encode equal finite fields on both axes.");

    policy_probe.set_size_policy (fixed_policy);
    policy_probe.measure (UNBOUNDED_CONSTRAINTS);
    Clair.Test.Assertions.assert_true
      (reporter,
       policy_probe.get_measure_result = Guiyom.Measure_Result'
         (minimum   => (width => 15, height => 25),
          preferred => (width => 15, height => 25)),
       "Fixed size must set minimum, preferred, and maximum together.");

    policy_probe.measure (stronger_than_fixed);
    Clair.Test.Assertions.assert_true
      (reporter,
       policy_probe.get_measure_result = Guiyom.Measure_Result'
         (minimum   => (width => 20, height => 20),
          preferred => (width => 20, height => 20)),
       "Parent constraints must compose after fixed size policy.");
  end test_size_policy_parent_conflicts_and_fixed;

  procedure test_size_policy_boundary_values
    (reporter : in out Clair.Test.Reporter.Context)
  is
    policy_probe : Probe;
    near_last : constant Guiyom.Size_Policy :=
      (horizontal =>
         (minimum =>
            (kind => Guiyom.Finite_Extent,
             value => Guiyom.Extent'last - 1),
          preferred =>
            (kind => Guiyom.Finite_Extent,
             value => Guiyom.Extent'last),
          maximum =>
            (kind => Guiyom.Finite_Maximum,
             value => Guiyom.Extent'last)),
       vertical => Guiyom.DEFAULT_SIZE_POLICY.vertical);
    mixed : constant Guiyom.Size_Policy :=
      (horizontal =>
         (minimum   => (kind => Guiyom.Unspecified_Extent),
          preferred => (kind => Guiyom.Unspecified_Extent),
          maximum   => (kind => Guiyom.Unbounded_Maximum)),
       vertical =>
         (minimum   => (kind => Guiyom.Finite_Extent, value => 7),
          preferred => (kind => Guiyom.Finite_Extent, value => 7),
          maximum   => (kind => Guiyom.Finite_Maximum, value => 7)));
  begin
    policy_probe.intrinsic :=
      (minimum =>
         (width => Guiyom.Extent'last - 2, height => 1),
       preferred =>
         (width => Guiyom.Extent'last - 1, height => 2));
    policy_probe.set_size_policy (near_last);
    policy_probe.measure (UNBOUNDED_CONSTRAINTS);
    Clair.Test.Assertions.assert_true
      (reporter,
       policy_probe.get_measure_result = Guiyom.Measure_Result'
         (minimum =>
            (width => Guiyom.Extent'last - 1, height => 1),
          preferred =>
            (width => Guiyom.Extent'last, height => 2)),
       "Policy composition near Extent'Last must not overflow.");

    policy_probe.intrinsic :=
      (minimum   => (width => 3, height => 4),
       preferred => (width => 5, height => 6));
    policy_probe.set_size_policy (Guiyom.maximum_size (0, 0));
    policy_probe.measure (UNBOUNDED_CONSTRAINTS);
    Clair.Test.Assertions.assert_true
      (reporter,
       policy_probe.get_measure_result = Guiyom.Measure_Result'
         (minimum   => (width => 0, height => 0),
          preferred => (width => 0, height => 0)),
       "Finite maximum zero must cap both composed fields to zero.");

    policy_probe.set_size_policy (Guiyom.fixed_size (0, 0));
    policy_probe.measure (UNBOUNDED_CONSTRAINTS);
    Clair.Test.Assertions.assert_true
      (reporter,
       policy_probe.get_measure_result = Guiyom.Measure_Result'
         (minimum   => (width => 0, height => 0),
          preferred => (width => 0, height => 0)),
       "A fully finite zero policy must remain valid.");

    policy_probe.intrinsic :=
      (minimum   => (width => 3, height => 2),
       preferred => (width => 5, height => 4));
    policy_probe.set_size_policy (mixed);
    policy_probe.measure (UNBOUNDED_CONSTRAINTS);
    Clair.Test.Assertions.assert_true
      (reporter,
       policy_probe.get_measure_result = Guiyom.Measure_Result'
         (minimum   => (width => 3, height => 7),
          preferred => (width => 5, height => 7)),
       "One axis may be unbounded while the other axis is fixed.");
  end test_size_policy_boundary_values;

  procedure test_destroyed_widget_rejects_size_policy
    (reporter : in out Clair.Test.Reporter.Context)
  is
    policy_probe : Probe;
    rejected     : Boolean := False;
  begin
    policy_probe.finalize;

    begin
      policy_probe.set_size_policy (Guiyom.preferred_size (10, 20));
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected,
       "A destroyed Widget must reject size policy mutation.");
  end test_destroyed_widget_rejects_size_policy;

  procedure test_arrange_commits_after_hook
    (reporter : in out Clair.Test.Reporter.Context)
  is
    arrange_probe : Probe;
    first : constant Guiyom.Rect :=
      (x => 1, y => 2, width => 30, height => 40);
    second : constant Guiyom.Rect :=
      (x => -5, y => 7, width => 50, height => 60);
  begin
    arrange_probe.arrange (first);

    Clair.Test.Assertions.assert_true
      (reporter,
       arrange_probe.observed_geometry = Guiyom.Rect'(0, 0, 0, 0),
       "Arrange hook must observe the previous committed geometry.");
    Clair.Test.Assertions.assert_true
      (reporter,
       arrange_probe.get_geometry = first,
       "Arrange must commit its allocation after the hook succeeds.");

    arrange_probe.arrange (second);

    Clair.Test.Assertions.assert_true
      (reporter,
       arrange_probe.observed_geometry = first,
       "A later hook must observe the preceding committed geometry.");
    Clair.Test.Assertions.assert_true
      (reporter,
       arrange_probe.get_geometry = second and then
       arrange_probe.arrange_calls = 2,
       "Each successful arrange must publish the supplied geometry once.");
  end test_arrange_commits_after_hook;

  procedure test_failed_arrange_preserves_geometry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    arrange_probe : Probe;
    committed : constant Guiyom.Rect :=
      (x => 3, y => 4, width => 70, height => 80);
    rejected : constant Guiyom.Rect :=
      (x => 9, y => 10, width => 90, height => 100);
    raised : Boolean := False;
  begin
    arrange_probe.arrange (committed);
    arrange_probe.fail_arrange := True;

    begin
      arrange_probe.arrange (rejected);
    exception
      when Program_Error =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter, raised, "The test arrange hook must raise.");
    Clair.Test.Assertions.assert_true
      (reporter,
       arrange_probe.observed_geometry = committed,
       "A failing hook must run before any new geometry is committed.");
    Clair.Test.Assertions.assert_true
      (reporter,
       arrange_probe.get_geometry = committed,
       "A failed arrange must preserve the previous geometry.");
  end test_failed_arrange_preserves_geometry;

  procedure test_arrange_rejects_negative_extents
    (reporter : in out Clair.Test.Reporter.Context)
  is
    arrange_probe : Probe;
    committed : constant Guiyom.Rect :=
      (x => 2, y => 3, width => 20, height => 30);
    calls_before : Natural;
    width_rejected  : Boolean := False;
    height_rejected : Boolean := False;
  begin
    arrange_probe.arrange (committed);
    calls_before := arrange_probe.arrange_calls;

    begin
      arrange_probe.arrange ((x => 0, y => 0, width => -1, height => 1));
    exception
      when Constraint_Error =>
        width_rejected := True;
    end;

    begin
      arrange_probe.arrange ((x => 0, y => 0, width => 1, height => -1));
    exception
      when Constraint_Error =>
        height_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       width_rejected and then height_rejected,
       "Arrange must reject negative width and height synchronously.");
    Clair.Test.Assertions.assert_true
      (reporter,
       arrange_probe.arrange_calls = calls_before,
       "Invalid geometry must be rejected before dispatching on_arrange.");
    Clair.Test.Assertions.assert_true
      (reporter,
       arrange_probe.get_geometry = committed,
       "Rejected geometry must preserve the previous committed snapshot.");
  end test_arrange_rejects_negative_extents;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Explicit measure limits", test_explicit_limits'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Measure constraint validation",
       test_constraint_validation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Measure result validation",
       test_measure_result_validation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Measure NVI composition",
       test_measure_composition'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Rejected measure preserves state",
       test_invalid_measure_preserves_state'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Size policy default and clear",
       test_size_policy_default_and_clear'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Size policy validation rollback",
       test_size_policy_validation_and_rollback'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Size policy measure composition",
       test_size_policy_measure_composition'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Size policy parent conflicts and fixed size",
       test_size_policy_parent_conflicts_and_fixed'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Size policy boundary values",
       test_size_policy_boundary_values'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Destroyed Widget rejects size policy",
       test_destroyed_widget_rejects_size_policy'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Arrange commits after hook",
       test_arrange_commits_after_hook'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Failed arrange preserves geometry",
       test_failed_arrange_preserves_geometry'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Arrange rejects negative extents",
       test_arrange_rejects_negative_extents'access);
  end run;

end Tests.Measure_Types;

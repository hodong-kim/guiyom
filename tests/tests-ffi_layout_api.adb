-- ============================================================================
-- tests-ffi_layout_api.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Interfaces.C;
with Guiyom;
with Guiyom.C;
with Guiyom.Widget_Address_Testing;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.Expander;
with Guiyom.Widget.Layout.Column;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.Layout.Form;
with Guiyom.Widget.Tester;

package body Tests.FFI_Layout_API is

  use type Guiyom.C.C_Int64;
  use type Guiyom.C.C_Status;
  use type Guiyom.C.C_UInt32;
  use type Guiyom.C.C_UInt64;
  use type Guiyom.C.C_Axis_Size_Policy;
  use type Guiyom.Coord;
  use type Guiyom.Rect;
  use type Guiyom.Size_Policy;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Widget.Layout.Column.Column_Access;
  use type Guiyom.Widget.Layout.Row.Row_Access;

  function handle (widget : Guiyom.Widget.Widget_Access)
     return Guiyom.C.Widget is
  begin
    return Guiyom.C.Widget(Guiyom.Widget_Address_Testing.to_address (widget));
  end handle;

  procedure destroy_widget (widget : in out Guiyom.Widget.Widget_Access) is
  begin
    Guiyom.Widget.destroy (widget);
  end destroy_widget;

  function succeeded (value : Interfaces.C.C_bool) return Boolean is
  begin
    return Boolean(value);
  end succeeded;

  UNBOUNDED_CONSTRAINTS : constant Guiyom.Measure_Constraints :=
    (horizontal => (minimum => 0, maximum => (kind => Guiyom.Unbounded)),
     vertical   => (minimum => 0, maximum => (kind => Guiyom.Unbounded)));

  type Layout_Probe is new Guiyom.Widget.Object with null record;
  type Layout_Probe_Access is access all Layout_Probe'class;

  overriding function on_measure
    (self        : in out Layout_Probe;
     constraints : Guiyom.Measure_Constraints)
     return Guiyom.Measure_Result
  is
    pragma unreferenced (self, constraints);
  begin
    return
      (minimum   => (width => 1, height => 1),
       preferred => (width => 1, height => 1));
  end on_measure;

  procedure test_abi_and_size_policy_round_trip
    (reporter : in out Clair.Test.Reporter.Context)
  is
    button : Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("FFI policy");
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(button);
    input  : aliased Guiyom.C.C_Size_Policy :=
      Guiyom.C.C_DEFAULT_SIZE_POLICY;
    output : aliased Guiyom.C.C_Size_Policy :=
      (horizontal =>
         (minimum_kind   => 16#FF#,
          preferred_kind => 16#FF#,
          maximum_kind   => 16#FF#,
          reserved       => 16#FF#,
          minimum_value   => 16#FF#,
          preferred_value => 16#FF#,
          maximum_value   => 16#FF#),
       vertical =>
         (minimum_kind   => 16#FF#,
          preferred_kind => 16#FF#,
          maximum_kind   => 16#FF#,
          reserved       => 16#FF#,
          minimum_value   => 16#FF#,
          preferred_value => 16#FF#,
          maximum_value   => 16#FF#));
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.C.C_Axis_Size_Policy'size = 320 and then
       Guiyom.C.C_Size_Policy'size = 640,
       "Ada C ABI policy sizes must be 40 and 80 bytes.");

    Clair.Test.Assertions.assert_true
      (reporter,
       succeeded
         (Guiyom.C.widget_set_size_policy
            (handle (widget), input'unchecked_access)) and then
       succeeded
         (Guiyom.C.widget_get_size_policy
            (handle (widget), output'unchecked_access)) and then
       output.horizontal = Guiyom.C.C_DEFAULT_AXIS_SIZE_POLICY and then
       output.vertical = Guiyom.C.C_DEFAULT_AXIS_SIZE_POLICY,
       "Zero initialized C policy must round trip canonically.");

    input.horizontal.minimum_kind :=
      Guiyom.C.C_OPTIONAL_EXTENT_FINITE;
    input.horizontal.minimum_value  := 0;
    input.horizontal.preferred_kind :=
      Guiyom.C.C_OPTIONAL_EXTENT_FINITE;
    input.horizontal.preferred_value := 20;
    input.horizontal.maximum_kind    :=
      Guiyom.C.C_POLICY_MAXIMUM_FINITE;
    input.horizontal.maximum_value := 40;
    input.vertical.preferred_kind  :=
      Guiyom.C.C_OPTIONAL_EXTENT_FINITE;
    input.vertical.preferred_value := Guiyom.C.C_Int64(Guiyom.Extent'last);
    input.vertical.maximum_kind    :=
      Guiyom.C.C_POLICY_MAXIMUM_UNBOUNDED;
    input.vertical.maximum_value := 77;

    Clair.Test.Assertions.assert_true
      (reporter,
       succeeded
         (Guiyom.C.widget_set_size_policy
            (handle (widget), input'unchecked_access)) and then
       succeeded
         (Guiyom.C.widget_get_size_policy
            (handle (widget), output'unchecked_access)),
       "Finite, zero, Extent'Last, and unbounded values must round trip.");

    Clair.Test.Assertions.assert_true
      (reporter,
       output.horizontal.minimum_value = 0 and then
       output.horizontal.preferred_value = 20 and then
       output.horizontal.maximum_value = 40 and then
       output.vertical.preferred_value = Guiyom.C.C_Int64
         (Guiyom.Extent'last) and then
       output.vertical.maximum_kind =
         Guiyom.C.C_POLICY_MAXIMUM_UNBOUNDED and then
       output.vertical.maximum_value = 0 and then
       output.vertical.reserved = 0,
       "Getter output must use canonical inactive values and reserved zero.");

    Clair.Test.Assertions.assert_true
      (reporter,
       succeeded
         (Guiyom.C.widget_clear_size_policy
            (handle (widget))) and then
       button.get_size_policy = Guiyom.DEFAULT_SIZE_POLICY,
       "FFI clear must delegate to Widget clear_size_policy.");

    destroy_widget (widget);
    button := null;
  exception
    when others =>
      if widget /= null then
        destroy_widget (widget);
      end if;
      button := null;
      raise;
  end test_abi_and_size_policy_round_trip;

  procedure test_size_policy_rejection_is_transactional
    (reporter : in out Clair.Test.Reporter.Context)
  is
    button : Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("FFI invalid policy");
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(button);
    input : aliased Guiyom.C.C_Size_Policy :=
      Guiyom.C.C_DEFAULT_SIZE_POLICY;
    before : Guiyom.Size_Policy;
  begin
    button.set_size_policy (Guiyom.fixed_size (9, 11));
    before := button.get_size_policy;

    input.horizontal.minimum_kind := 99;
    Clair.Test.Assertions.assert_false
      (reporter,
       succeeded
         (Guiyom.C.widget_set_size_policy
            (handle (widget), input'unchecked_access)),
       "Unknown minimum tag must be rejected.");

    input                     := Guiyom.C.C_DEFAULT_SIZE_POLICY;
    input.horizontal.reserved := 1;
    Clair.Test.Assertions.assert_false
      (reporter,
       succeeded
         (Guiyom.C.widget_set_size_policy
            (handle (widget), input'unchecked_access)),
       "Nonzero reserved field must be rejected.");

    input                         := Guiyom.C.C_DEFAULT_SIZE_POLICY;
    input.horizontal.minimum_kind :=
      Guiyom.C.C_OPTIONAL_EXTENT_FINITE;
    input.horizontal.minimum_value := -1;
    Clair.Test.Assertions.assert_false
      (reporter,
       succeeded
         (Guiyom.C.widget_set_size_policy
            (handle (widget), input'unchecked_access)),
       "Negative finite extent must be rejected.");

    input                         := Guiyom.C.C_DEFAULT_SIZE_POLICY;
    input.horizontal.minimum_kind :=
      Guiyom.C.C_OPTIONAL_EXTENT_FINITE;
    input.horizontal.minimum_value := 20;
    input.horizontal.maximum_kind  :=
      Guiyom.C.C_POLICY_MAXIMUM_FINITE;
    input.horizontal.maximum_value := 10;
    Clair.Test.Assertions.assert_false
      (reporter,
       succeeded
         (Guiyom.C.widget_set_size_policy
            (handle (widget), input'unchecked_access)),
       "Invalid explicit ordering must be rejected.");

    Clair.Test.Assertions.assert_true
      (reporter,
       button.get_size_policy = before and then
       not succeeded
         (Guiyom.C.widget_set_size_policy
            (Guiyom.C.NULL_WIDGET, input'unchecked_access)) and then
       not succeeded
         (Guiyom.C.widget_set_size_policy
            (handle (widget), null)) and then
       not succeeded
         (Guiyom.C.widget_get_size_policy
            (handle (widget), null)),
       "Rejected input must preserve policy and reject null pointers.");

    button.all.finalize;
    Clair.Test.Assertions.assert_false
      (reporter,
       succeeded
         (Guiyom.C.widget_clear_size_policy
            (handle (widget))),
       "Destroyed Widget must be rejected without crossing the C boundary.");

    destroy_widget (widget);
    button := null;
  exception
    when others =>
      if widget /= null then
        destroy_widget (widget);
      end if;
      button := null;
      raise;
  end test_size_policy_rejection_is_transactional;

  procedure test_box_spacing_c_boundary_rejects_negative
    (reporter : in out Clair.Test.Reporter.Context)
  is
    row : Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    first  : Layout_Probe_Access := new Layout_Probe;
    second : Layout_Probe_Access := new Layout_Probe;
    row_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(row);
    before_negative : Guiyom.Rect;
    after_negative  : Guiyom.Rect;
    after_positive  : Guiyom.Rect;
  begin
    row.add_child (Guiyom.Widget.Widget_Access(first));
    row.add_child (Guiyom.Widget.Widget_Access(second));
    row.set_spacing (5);
    row.measure (UNBOUNDED_CONSTRAINTS);
    row.arrange ((x => 0, y => 0, width => 10, height => 1));
    before_negative := second.get_geometry;

    Guiyom.C.widget_layout_box_set_spacing (handle (row_widget), -1);
    row.measure (UNBOUNDED_CONSTRAINTS);
    row.arrange ((x => 0, y => 0, width => 10, height => 1));
    after_negative := second.get_geometry;

    Guiyom.C.widget_layout_box_set_spacing (handle (row_widget), 7);
    row.measure (UNBOUNDED_CONSTRAINTS);
    row.arrange ((x => 0, y => 0, width => 10, height => 1));
    after_positive := second.get_geometry;

    Clair.Test.Assertions.assert_true
      (reporter,
       before_negative.x = 6 and then
       after_negative = before_negative and then
       after_positive.x = 8,
       "The signed C spacing boundary must reject negative input without " &
       "mutation or Ada exception escape, while accepting non-negative gap.");

    destroy_widget (row_widget);
    row := null;
    first := null;
    second := null;
  exception
    when others =>
      if row_widget /= null then
        destroy_widget (row_widget);
      end if;
      row := null;
      first := null;
      second := null;
      raise;
  end test_box_spacing_c_boundary_rejects_negative;

  procedure test_box_child_grow_round_trip_and_rejection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    row : Guiyom.Widget.Layout.Row.Row_Access :=
      Guiyom.Widget.Layout.Row.create;
    column : Guiyom.Widget.Layout.Column.Column_Access :=
      Guiyom.Widget.Layout.Column.create;
    child : Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("grow child");
    unrelated : Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("unrelated");
    row_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(row);
    column_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(column);
    child_widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(child);
    unrelated_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(unrelated);
    output : aliased Guiyom.C.C_UInt64 := 99;
  begin
    row.add_child (child_widget);
    Clair.Test.Assertions.assert_true
      (reporter,
       succeeded
         (Guiyom.C.widget_layout_box_set_child_grow_weight
            (handle (row_widget), handle (child_widget), 0)) and then
       succeeded
         (Guiyom.C.widget_layout_box_get_child_grow_weight
            (handle (row_widget), handle (child_widget),
             output'unchecked_access)) and then
       output = 0,
       "Row direct child grow zero must be distinguishable from failure.");

    Clair.Test.Assertions.assert_true
      (reporter,
       succeeded
         (Guiyom.C.widget_layout_box_set_child_grow_weight
            (handle (row_widget), handle (child_widget),
             Guiyom.C.C_UInt64(Natural'last))) and then
       succeeded
         (Guiyom.C.widget_layout_box_get_child_grow_weight
            (handle (row_widget), handle (child_widget),
             output'unchecked_access)) and then
       output = Guiyom.C.C_UInt64(Natural'last),
       "Natural'Last grow must round trip without truncation.");

    Clair.Test.Assertions.assert_false
      (reporter,
       succeeded
         (Guiyom.C.widget_layout_box_set_child_grow_weight
            (handle (row_widget), handle (child_widget),
             Guiyom.C.C_UInt64(Natural'last) + 1)),
       "Grow above Natural'Last must be rejected.");

    Clair.Test.Assertions.assert_false
      (reporter,
       succeeded
         (Guiyom.C.widget_layout_box_get_child_grow_weight
            (handle (row_widget), handle (unrelated_widget),
             output'unchecked_access)),
       "Unrelated child must be rejected.");

    column.add_child (child_widget);
    Clair.Test.Assertions.assert_true
      (reporter,
       not succeeded
         (Guiyom.C.widget_layout_box_get_child_grow_weight
            (handle (row_widget), handle (child_widget),
             output'unchecked_access)) and then
       succeeded
         (Guiyom.C.widget_layout_box_get_child_grow_weight
            (handle (column_widget), handle (child_widget),
             output'unchecked_access)) and then
       output = 0,
       "Reparenting must discard old grow and start at zero in the new Box.");

    Clair.Test.Assertions.assert_false
      (reporter,
       succeeded
         (Guiyom.C.widget_layout_box_set_child_grow_weight
            (handle (unrelated_widget), handle (child_widget), 1)) or else
       succeeded
         (Guiyom.C.widget_layout_box_get_child_grow_weight
            (Guiyom.C.NULL_WIDGET, handle (child_widget),
             output'unchecked_access)) or else
       succeeded
         (Guiyom.C.widget_layout_box_get_child_grow_weight
            (handle (column_widget), handle (child_widget), null)),
       "Non-Box, null layout, and null output must be rejected.");

    destroy_widget (row_widget);
    row := null;
    destroy_widget (column_widget);
    column := null;
    child  := null;
    destroy_widget (unrelated_widget);
    unrelated := null;
  exception
    when others =>
      if row_widget /= null then
        destroy_widget (row_widget);
      end if;
      if column_widget /= null then
        destroy_widget (column_widget);
      end if;
      if unrelated_widget /= null then
        destroy_widget (unrelated_widget);
      end if;
      row       := null;
      column    := null;
      child     := null;
      unrelated := null;
      raise;
  end test_box_child_grow_round_trip_and_rejection;

  procedure test_child_adoption_reports_transfer_on_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    parent_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe;
    child  : Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("FFI adopted child");
    child_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(child);
    transferred : aliased Interfaces.C.C_bool := Interfaces.C.C_bool(True);
    status : Guiyom.C.C_Status;
  begin
    status := Guiyom.C.widget_add_child
      (Guiyom.C.NULL_WIDGET,
       handle (child_widget),
       transferred'unchecked_access);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_INVALID_ARGUMENT and then
       not Boolean(transferred),
       "Widget adoption must clear transfer output before validation.");

    Guiyom.Widget.Tester.fail_next_root_layout_invalidation_for_test
      (parent_widget);
    status := Guiyom.C.widget_add_child
      (handle (parent_widget),
       handle (child_widget),
       transferred'unchecked_access);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_INTERNAL_ERROR and then
       Boolean(transferred) and then
       child.get_parent = parent_widget,
       "Post-attach Widget failure must report that caller ownership was lost.");

    destroy_widget (parent_widget);
    child := null;
    child_widget := null;
  exception
    when others =>
      if parent_widget /= null then
        destroy_widget (parent_widget);
      elsif child_widget /= null then
        destroy_widget (child_widget);
      end if;
      child := null;
      child_widget := null;
      raise;
  end test_child_adoption_reports_transfer_on_failure;

  procedure test_expander_adoption_reports_transfer
    (reporter : in out Clair.Test.Reporter.Context)
  is
    expander : Guiyom.Widget.Expander.Expander_Access :=
      Guiyom.Widget.Expander.create ("FFI expander");
    child : Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("FFI expander child");
    expander_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(expander);
    child_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(child);
    transferred : aliased Interfaces.C.C_bool := Interfaces.C.C_bool(False);
    status : Guiyom.C.C_Status;
  begin
    status := Guiyom.C.widget_expander_set_content
      (handle (expander_widget),
       handle (child_widget),
       transferred'unchecked_access);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then
       Boolean(transferred) and then
       child.get_parent = expander_widget,
       "Expander content adoption must report structural ownership transfer.");

    -- The Expander owns child after the successful call. Clear the local owner
    -- view before asking the Expander to destroy its current content.
    child := null;
    child_widget := null;
    transferred := Interfaces.C.C_bool(True);
    status := Guiyom.C.widget_expander_set_content
      (handle (expander_widget),
       Guiyom.C.NULL_WIDGET,
       transferred'unchecked_access);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then not Boolean(transferred),
       "Clearing Expander content must transfer no new child ownership.");

    destroy_widget (expander_widget);
    expander := null;
  exception
    when others =>
      if expander_widget /= null then
        destroy_widget (expander_widget);
      elsif child_widget /= null then
        destroy_widget (child_widget);
      end if;
      expander := null;
      child := null;
      child_widget := null;
      raise;
  end test_expander_adoption_reports_transfer;

  procedure test_expander_post_adoption_failure_reports_transfer
    (reporter : in out Clair.Test.Reporter.Context)
  is
    parent_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe;
    expander : Guiyom.Widget.Expander.Expander_Access :=
      Guiyom.Widget.Expander.create ("FFI failing expander");
    child : Guiyom.Widget.Button.Button_Access :=
      Guiyom.Widget.Button.create ("FFI failing expander child");
    expander_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(expander);
    child_widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(child);
    transferred : aliased Interfaces.C.C_bool := Interfaces.C.C_bool(False);
    status : Guiyom.C.C_Status;
  begin
    parent_widget.add_child (expander_widget);
    Guiyom.Widget.Tester.fail_next_root_layout_invalidation_for_test
      (parent_widget);

    status := Guiyom.C.widget_expander_set_content
      (handle (expander_widget),
       handle (child_widget),
       transferred'unchecked_access);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_INTERNAL_ERROR and then
       Boolean(transferred) and then
       child.get_parent = expander_widget,
       "Post-attach Expander failure must preserve unambiguous child ownership.");

    destroy_widget (parent_widget);
    expander := null;
    child := null;
    expander_widget := null;
    child_widget := null;
  exception
    when others =>
      if parent_widget /= null then
        destroy_widget (parent_widget);
      elsif expander_widget /= null then
        destroy_widget (expander_widget);
      elsif child_widget /= null then
        destroy_widget (child_widget);
      end if;
      expander := null;
      child := null;
      expander_widget := null;
      child_widget := null;
      raise;
  end test_expander_post_adoption_failure_reports_transfer;

  procedure test_form_api (reporter : in out Clair.Test.Reporter.Context) is
    parent : Guiyom.Widget.Widget_Access
      := Guiyom.Widget.Tester.create_root_endpoint_probe;
    form : constant Guiyom.Widget.Layout.Form.Form_Access
      := Guiyom.Widget.Layout.Form.create;
    owner : constant Guiyom.Widget.Widget_Access
      := Guiyom.Widget.Widget_Access(form);
    child : Guiyom.Widget.Widget_Access := new Layout_Probe;
    child2 : Guiyom.Widget.Widget_Access := new Layout_Probe;
    transferred : aliased Interfaces.C.C_bool := Interfaces.C.C_bool(False);
    status : Guiyom.C.C_Status;
  begin
    parent.add_child (owner);
    Clair.Test.Assertions.assert_true (reporter,
      Guiyom.C.widget_layout_form_set_spacing (handle(owner),
        -1) = Guiyom.C.C_STATUS_INVALID_ARGUMENT
      and then Guiyom.C.widget_layout_form_set_padding (handle(owner), 0, -1,
        0, 0) = Guiyom.C.C_STATUS_INVALID_ARGUMENT,
      "C Form rejects negative layout extents.");
    Clair.Test.Assertions.assert_true (reporter,
      Guiyom.C.widget_layout_form_set_spacing (handle(owner),
        8) = Guiyom.C.C_STATUS_OK
      and then Guiyom.C.widget_layout_form_set_padding (handle(owner), 1, 2,
        3, 4) = Guiyom.C.C_STATUS_OK,
      "C Form accepts nonnegative spacing/padding.");
    status := Guiyom.C.widget_layout_form_add_cell (handle(owner),
      handle(child), 0,
      Guiyom.C.C_FORM_LABEL_CELL, transferred'unchecked_access);
    Clair.Test.Assertions.assert_true (reporter,
      status = Guiyom.C.C_STATUS_INVALID_ARGUMENT
        and then not Boolean(transferred) and then child.get_parent = null,
      "C Form rejects row zero without transfer.");
    status := Guiyom.C.widget_layout_form_add_cell (handle(owner),
      handle(child), 1,
      2, transferred'unchecked_access);
    Clair.Test.Assertions.assert_true (reporter,
      status = Guiyom.C.C_STATUS_INVALID_ARGUMENT
        and then not Boolean(transferred),
      "C Form rejects an unknown cell role.");
    status := Guiyom.C.widget_layout_form_add_cell (handle(owner),
      handle(child), 1,
      Guiyom.C.C_FORM_LABEL_CELL, transferred'unchecked_access);
    Clair.Test.Assertions.assert_true (reporter,
      status = Guiyom.C.C_STATUS_OK and then Boolean(transferred)
        and then child.get_parent = owner,
      "C Form reports exact successful cell adoption.");
    child := null;
    status := Guiyom.C.widget_layout_form_add_cell (handle(owner),
      handle(child2), 1,
      Guiyom.C.C_FORM_LABEL_CELL, transferred'unchecked_access);
    Clair.Test.Assertions.assert_true (reporter,
      status = Guiyom.C.C_STATUS_INTERNAL_ERROR
        and then not Boolean(transferred) and then child2.get_parent = null,
      "C Form occupied-cell failure preserves detached ownership.");
    Guiyom.Widget.Tester.fail_next_root_layout_invalidation_for_test (parent);
    status := Guiyom.C.widget_layout_form_add_cell (handle(owner),
      handle(child2), 1,
      Guiyom.C.C_FORM_VALUE_CELL, transferred'unchecked_access);
    Clair.Test.Assertions.assert_true (reporter,
      status = Guiyom.C.C_STATUS_INTERNAL_ERROR and then Boolean(transferred)
        and then child2.get_parent = owner,
      "C Form post-adoption invalidation failure still reports ownership " &
        "transfer.");
    child2 := null;
    Guiyom.Widget.destroy (parent);
  exception
    when others =>
      if child /= null
        and then child.get_parent = null then Guiyom.Widget.destroy (child);
        end if;
      if child2 /= null
        and then child2.get_parent = null then Guiyom.Widget.destroy (child2);
        end if;
      Guiyom.Widget.destroy (parent);
      raise;
  end test_form_api;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario (reporter,
      "FFI Form admission and geometry options", test_form_api'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "FFI layout ABI and Size Policy round trip",
       test_abi_and_size_policy_round_trip'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "FFI Size Policy rejection is transactional",
       test_size_policy_rejection_is_transactional'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "FFI Box spacing rejects negative input",
       test_box_spacing_c_boundary_rejects_negative'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "FFI Box child grow round trip and rejection",
       test_box_child_grow_round_trip_and_rejection'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "FFI Widget adoption reports post-transfer failure ownership",
       test_child_adoption_reports_transfer_on_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "FFI Expander adoption and clear report ownership",
       test_expander_adoption_reports_transfer'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "FFI Expander post-transfer failure reports ownership",
       test_expander_post_adoption_failure_reports_transfer'access);
  end run;

end Tests.FFI_Layout_API;

-- ============================================================================
-- tests-tooltip.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom.Widget;
with Guiyom.Widget.Tester;
with System;

package body Tests.Tooltip is

  use type Guiyom.Widget.Widget_Access;

  finalize_count : aliased Natural := 0;

  procedure destroy_probe (widget : in out Guiyom.Widget.Widget_Access) is
  begin
    Guiyom.Widget.destroy (widget);
  end destroy_probe;

  procedure test_set_replace_clear_and_no_churn
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (finalize_count'access);
    first_address : System.Address;
    exact_bound   : constant String (1 .. 1_024) := (others => 'x');
  begin
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Widget.Tester.has_tooltip_storage_for_test (widget.all),
       False,
       "A Widget without Tooltip text must own no Tooltip heap storage.");

    widget.all.set_tooltip_text ("Open file");
    Clair.Test.Assertions.assert_equal_string
      (reporter,
       Guiyom.Widget.Tester.tooltip_text_for_test (widget.all),
       "Open file",
       "Tooltip setter must publish the configured text.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Widget.Tester.has_tooltip_storage_for_test (widget.all),
       True,
       "Non-empty Tooltip text must own storage.");

    first_address :=
      Guiyom.Widget.Tester.tooltip_storage_address_for_test (widget.all);
    widget.all.set_tooltip_text ("Open file");
    Clair.Test.Assertions.assert_equal_address
      (reporter,
       Guiyom.Widget.Tester.tooltip_storage_address_for_test (widget.all),
       first_address,
       "Equal Tooltip assignment must preserve the existing owned value.");

    widget.all.set_tooltip_text ("Save file");
    Clair.Test.Assertions.assert_equal_string
      (reporter,
       Guiyom.Widget.Tester.tooltip_text_for_test (widget.all),
       "Save file",
       "Tooltip replacement must publish the new value.");

    widget.all.set_tooltip_text (exact_bound);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Tester.tooltip_text_for_test (widget.all)'length,
       1_024,
       "The exact Tooltip byte bound must be accepted without truncation.");

    widget.all.set_tooltip_text ("");
    Clair.Test.Assertions.assert_equal_string
      (reporter,
       Guiyom.Widget.Tester.tooltip_text_for_test (widget.all),
       "",
       "Empty Tooltip text must remove the semantic value.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Widget.Tester.has_tooltip_storage_for_test (widget.all),
       False,
       "Clearing Tooltip text must release its heap storage.");

    destroy_probe (widget);
  end test_set_replace_clear_and_no_churn;

  procedure test_invalid_and_over_bound_rejection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (finalize_count'access);
    invalid_utf8 : constant String :=
      [1 => Character'val (16#FF#)];
    over_bound : constant String (1 .. 1_025) := (others => 'x');
    invalid_raised : Boolean := False;
    bound_raised   : Boolean := False;
  begin
    widget.all.set_tooltip_text ("stable");

    begin
      widget.all.set_tooltip_text (invalid_utf8);
    exception
      when Constraint_Error =>
        invalid_raised := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       invalid_raised,
       True,
       "Malformed Tooltip UTF-8 must be rejected explicitly.");
    Clair.Test.Assertions.assert_equal_string
      (reporter,
       Guiyom.Widget.Tester.tooltip_text_for_test (widget.all),
       "stable",
       "Malformed UTF-8 rejection must preserve the previous Tooltip value.");

    begin
      widget.all.set_tooltip_text (over_bound);
    exception
      when Constraint_Error =>
        bound_raised := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       bound_raised,
       True,
       "Tooltip text above 1024 UTF-8 bytes must be rejected.");
    Clair.Test.Assertions.assert_equal_string
      (reporter,
       Guiyom.Widget.Tester.tooltip_text_for_test (widget.all),
       "stable",
       "Over-bound rejection must preserve the previous Tooltip value.");

    destroy_probe (widget);
  end test_invalid_and_over_bound_rejection;

  procedure test_allocation_failure_preserves_value
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (finalize_count'access);
    before_address : System.Address;
    raised : Boolean := False;
  begin
    widget.all.set_tooltip_text ("stable");
    before_address :=
      Guiyom.Widget.Tester.tooltip_storage_address_for_test (widget.all);

    begin
      Guiyom.Widget.Tester.set_tooltip_text_allocation_failure_for_test
        (widget.all, "replacement");
    exception
      when Storage_Error =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised,
       True,
       "Injected Tooltip candidate allocation failure must propagate.");
    Clair.Test.Assertions.assert_equal_string
      (reporter,
       Guiyom.Widget.Tester.tooltip_text_for_test (widget.all),
       "stable",
       "Tooltip allocation failure must preserve the committed value.");
    Clair.Test.Assertions.assert_equal_address
      (reporter,
       Guiyom.Widget.Tester.tooltip_storage_address_for_test (widget.all),
       before_address,
       "Tooltip allocation failure must preserve owned storage identity.");

    destroy_probe (widget);
  end test_allocation_failure_preserves_value;

  procedure test_destroying_rejects_mutation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (finalize_count'access);
    raised : Boolean := False;
  begin
    widget.all.set_tooltip_text ("stable");
    Guiyom.Widget.Tester.begin_finalization_for_test (widget.all);

    begin
      widget.all.set_tooltip_text ("late");
    exception
      when Program_Error =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised,
       True,
       "Tooltip mutation must reject a Widget after Destroying admission closes.");

    widget.all.finalize;
    Guiyom.Widget.destroy (widget);
  end test_destroying_rejects_mutation;

  procedure test_concurrent_mutation_serializes
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (finalize_count'access);

    protected failure_state is
      procedure mark_failed;
      function failed return Boolean;
    private
      value : Boolean := False;
    end failure_state;

    protected body failure_state is
      procedure mark_failed is
      begin
        value := True;
      end mark_failed;

      function failed return Boolean is
      begin
        return value;
      end failed;
    end failure_state;

    task type writer (first : Boolean) is
      entry wait;
    end writer;

    task body writer is
    begin
      begin
        for iteration in 1 .. 500 loop
          if first then
            widget.all.set_tooltip_text ("alpha");
          else
            widget.all.set_tooltip_text ("beta");
          end if;
        end loop;
      exception
        when others =>
          failure_state.mark_failed;
      end;
      accept wait;
    end writer;

    writer_a : writer (True);
    writer_b : writer (False);
  begin
    writer_a.wait;
    writer_b.wait;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       failure_state.failed,
       False,
       "Concurrent Tooltip mutations must not fail or deadlock.");

    declare
      final_text : constant String :=
        Guiyom.Widget.Tester.tooltip_text_for_test (widget.all);
    begin
      Clair.Test.Assertions.assert_equal_boolean
        (reporter,
         final_text = "alpha" or else final_text = "beta",
         True,
         "Concurrent Tooltip publication must expose one complete committed value.");
    end;

    destroy_probe (widget);
  end test_concurrent_mutation_serializes;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tooltip semantic set replace clear and no churn",
       test_set_replace_clear_and_no_churn'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tooltip invalid and over-bound rejection",
       test_invalid_and_over_bound_rejection'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tooltip allocation failure rollback",
       test_allocation_failure_preserves_value'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tooltip mutation rejects Destroying Widget",
       test_destroying_rejects_mutation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Tooltip concurrent mutation serialization",
       test_concurrent_mutation_serializes'access);
  end run;

end Tests.Tooltip;

-- ============================================================================
-- tests-protocol_indexed_items.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom.Protocol.Indexed_Items;

package body Tests.Protocol_Indexed_Items is

  use type Guiyom.Protocol.Indexed_Items.Rebase_Kind;

  procedure test_insertion_shifts_survivor
    (reporter : in out Clair.Test.Reporter.Context)
  is
    splice : constant Guiyom.Protocol.Indexed_Items.Splice :=
      Guiyom.Protocol.Indexed_Items.make_splice
        (after_count   => 4,
         position      => 2,
         removed_count => 0,
         added_count   => 1);
    result : constant Guiyom.Protocol.Indexed_Items.Rebase_Result :=
      Guiyom.Protocol.Indexed_Items.rebase_index (3, splice);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       result.index = 4 and then
       result.kind = Guiyom.Protocol.Indexed_Items.Index_Shifted,
       "Insertion must shift surviving indices at or after the splice.");
  end test_insertion_shifts_survivor;

  procedure test_append_preserves_existing_index
    (reporter : in out Clair.Test.Reporter.Context)
  is
    splice : constant Guiyom.Protocol.Indexed_Items.Splice :=
      Guiyom.Protocol.Indexed_Items.make_splice
        (after_count   => 3,
         position      => 3,
         removed_count => 0,
         added_count   => 1);
    result : constant Guiyom.Protocol.Indexed_Items.Rebase_Result :=
      Guiyom.Protocol.Indexed_Items.rebase_index (2, splice);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       result.index = 2 and then
       result.kind = Guiyom.Protocol.Indexed_Items.Index_Unchanged,
       "Appending after the model must preserve existing indices.");
  end test_append_preserves_existing_index;

  procedure test_removal_marks_removed_index
    (reporter : in out Clair.Test.Reporter.Context)
  is
    splice : constant Guiyom.Protocol.Indexed_Items.Splice :=
      Guiyom.Protocol.Indexed_Items.make_splice
        (after_count   => 3,
         position      => 2,
         removed_count => 2,
         added_count   => 1);
    result : constant Guiyom.Protocol.Indexed_Items.Rebase_Result :=
      Guiyom.Protocol.Indexed_Items.rebase_index (3, splice);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       result.index = 0 and then
       result.kind = Guiyom.Protocol.Indexed_Items.Index_Removed,
       "An index inside the removed pre-splice range must be removed.");
  end test_removal_marks_removed_index;

  procedure test_removal_rebases_later_index
    (reporter : in out Clair.Test.Reporter.Context)
  is
    splice : constant Guiyom.Protocol.Indexed_Items.Splice :=
      Guiyom.Protocol.Indexed_Items.make_splice
        (after_count   => 3,
         position      => 2,
         removed_count => 2,
         added_count   => 1);
    result : constant Guiyom.Protocol.Indexed_Items.Rebase_Result :=
      Guiyom.Protocol.Indexed_Items.rebase_index (4, splice);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       result.index = 3 and then
       result.kind = Guiyom.Protocol.Indexed_Items.Index_Shifted,
       "A surviving later index must retain its post-splice identity.");
  end test_removal_rebases_later_index;

  procedure test_equal_replacement_preserves_later_ordinal
    (reporter : in out Clair.Test.Reporter.Context)
  is
    splice : constant Guiyom.Protocol.Indexed_Items.Splice :=
      Guiyom.Protocol.Indexed_Items.make_splice
        (after_count   => 4,
         position      => 2,
         removed_count => 2,
         added_count   => 2);
    result : constant Guiyom.Protocol.Indexed_Items.Rebase_Result :=
      Guiyom.Protocol.Indexed_Items.rebase_index (4, splice);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       result.index = 4 and then
       result.kind = Guiyom.Protocol.Indexed_Items.Index_Unchanged,
       "Equal-size replacement must preserve later surviving ordinals.");
  end test_equal_replacement_preserves_later_ordinal;

  procedure test_invalid_added_count_is_rejected
    (reporter : in out Clair.Test.Reporter.Context)
  is
    raised_error : Boolean := False;
  begin
    begin
      declare
        splice : constant Guiyom.Protocol.Indexed_Items.Splice :=
          Guiyom.Protocol.Indexed_Items.make_splice
            (after_count   => 1,
             position      => 1,
             removed_count => 0,
             added_count   => 2);
        pragma unreferenced (splice);
      begin
        null;
      end;
    exception
      when Program_Error =>
        raised_error := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       raised_error,
       "A splice cannot add more items than the post-splice model contains.");
  end test_invalid_added_count_is_rejected;

  procedure test_invalid_removal_range_is_rejected
    (reporter : in out Clair.Test.Reporter.Context)
  is
    raised_error : Boolean := False;
  begin
    begin
      declare
        splice : constant Guiyom.Protocol.Indexed_Items.Splice :=
          Guiyom.Protocol.Indexed_Items.make_splice
            (after_count   => 1,
             position      => 3,
             removed_count => 2,
             added_count   => 0);
        pragma unreferenced (splice);
      begin
        null;
      end;
    exception
      when Program_Error =>
        raised_error := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       raised_error,
       "Removal must remain inside the reconstructed pre-splice model.");
  end test_invalid_removal_range_is_rejected;

  procedure test_invalid_insertion_position_is_rejected
    (reporter : in out Clair.Test.Reporter.Context)
  is
    raised_error : Boolean := False;
  begin
    begin
      declare
        splice : constant Guiyom.Protocol.Indexed_Items.Splice :=
          Guiyom.Protocol.Indexed_Items.make_splice
            (after_count   => 3,
             position      => 4,
             removed_count => 0,
             added_count   => 1);
        pragma unreferenced (splice);
      begin
        null;
      end;
    exception
      when Program_Error =>
        raised_error := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       raised_error,
       "Insertion position must not skip beyond the pre-splice model end.");
  end test_invalid_insertion_position_is_rejected;

  procedure test_before_count_overflow_is_rejected
    (reporter : in out Clair.Test.Reporter.Context)
  is
    raised_error : Boolean := False;
  begin
    begin
      declare
        splice : constant Guiyom.Protocol.Indexed_Items.Splice :=
          Guiyom.Protocol.Indexed_Items.make_splice
            (after_count   => Natural'last,
             position      => 1,
             removed_count => 1,
             added_count   => 0);
        pragma unreferenced (splice);
      begin
        null;
      end;
    exception
      when Program_Error =>
        raised_error := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       raised_error,
       "Splice reconstruction must reject Natural before-count overflow.");
  end test_before_count_overflow_is_rejected;

  procedure test_out_of_model_index_is_rejected
    (reporter : in out Clair.Test.Reporter.Context)
  is
    splice : constant Guiyom.Protocol.Indexed_Items.Splice :=
      Guiyom.Protocol.Indexed_Items.make_splice
        (after_count   => 2,
         position      => 1,
         removed_count => 0,
         added_count   => 0);
    raised_error : Boolean := False;
  begin
    begin
      declare
        result : constant Guiyom.Protocol.Indexed_Items.Rebase_Result :=
          Guiyom.Protocol.Indexed_Items.rebase_index (3, splice);
        pragma unreferenced (result);
      begin
        null;
      end;
    exception
      when Program_Error =>
        raised_error := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       raised_error,
       "Rebasing must reject an index outside the pre-splice model.");
  end test_out_of_model_index_is_rejected;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Indexed insertion shifts surviving ordinal",
       test_insertion_shifts_survivor'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Indexed append preserves existing ordinal",
       test_append_preserves_existing_index'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Indexed removal marks removed ordinal",
       test_removal_marks_removed_index'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Indexed removal rebases later ordinal",
       test_removal_rebases_later_index'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Equal indexed replacement preserves later ordinal",
       test_equal_replacement_preserves_later_ordinal'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Indexed splice rejects excessive added count",
       test_invalid_added_count_is_rejected'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Indexed splice rejects invalid removal range",
       test_invalid_removal_range_is_rejected'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Indexed splice rejects skipped insertion position",
       test_invalid_insertion_position_is_rejected'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Indexed splice rejects before-count overflow",
       test_before_count_overflow_is_rejected'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Indexed rebase rejects out-of-model index",
       test_out_of_model_index_is_rejected'access);
  end run;

end Tests.Protocol_Indexed_Items;

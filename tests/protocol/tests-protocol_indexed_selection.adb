-- ============================================================================
-- tests-protocol_indexed_selection.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom.Protocol.Indexed_Items;
with Guiyom.Protocol.Indexed_Selection;

package body Tests.Protocol_Indexed_Selection is

  use type Guiyom.Protocol.Indexed_Selection.Change_Kind;

  procedure test_direct_request_changes_semantic_selection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    selection : Natural := 1;
    change    : Guiyom.Protocol.Indexed_Selection.Change_Kind;
  begin
    Guiyom.Protocol.Indexed_Selection.commit_request_locked
      (selection  => selection,
       item_count => 3,
       requested  => 2,
       change     => change);

    Clair.Test.Assertions.assert_true
      (reporter,
       selection = 2 and then
       change = Guiyom.Protocol.Indexed_Selection.Semantic_Change,
       "A different valid requested index is a semantic selection change.");
  end test_direct_request_changes_semantic_selection;

  procedure test_repeated_request_is_no_change
    (reporter : in out Clair.Test.Reporter.Context)
  is
    selection : Natural := 2;
    change    : Guiyom.Protocol.Indexed_Selection.Change_Kind;
  begin
    Guiyom.Protocol.Indexed_Selection.commit_request_locked
      (selection  => selection,
       item_count => 3,
       requested  => 2,
       change     => change);

    Clair.Test.Assertions.assert_true
      (reporter,
       selection = 2 and then
       change = Guiyom.Protocol.Indexed_Selection.No_Change,
       "Repeating the committed selection must be a semantic no-op.");
  end test_repeated_request_is_no_change;

  procedure test_invalid_request_is_transactional
    (reporter : in out Clair.Test.Reporter.Context)
  is
    selection    : Natural := 2;
    change       : Guiyom.Protocol.Indexed_Selection.Change_Kind :=
      Guiyom.Protocol.Indexed_Selection.No_Change;
    raised_error : Boolean := False;
  begin
    begin
      Guiyom.Protocol.Indexed_Selection.commit_request_locked
        (selection  => selection,
         item_count => 3,
         requested  => 4,
         change     => change);
    exception
      when Program_Error =>
        raised_error := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       raised_error and then selection = 2,
       "Out-of-range direct selection must be rejected before mutation.");
  end test_invalid_request_is_transactional;

  procedure test_invalid_current_selection_is_not_hidden
    (reporter : in out Clair.Test.Reporter.Context)
  is
    selection    : Natural := 4;
    change       : Guiyom.Protocol.Indexed_Selection.Change_Kind :=
      Guiyom.Protocol.Indexed_Selection.No_Change;
    raised_error : Boolean := False;
  begin
    begin
      Guiyom.Protocol.Indexed_Selection.commit_request_locked
        (selection  => selection,
         item_count => 3,
         requested  => 1,
         change     => change);
    exception
      when Program_Error =>
        raised_error := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       raised_error and then selection = 4,
       "Direct request must not hide a stale authoritative selection.");
  end test_invalid_current_selection_is_not_hidden;

  procedure test_revalidation_clears_invalid_selection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    selection : Natural := 4;
    change    : Guiyom.Protocol.Indexed_Selection.Change_Kind;
  begin
    Guiyom.Protocol.Indexed_Selection.commit_revalidate_locked
      (selection  => selection,
       item_count => 3,
       change     => change);

    Clair.Test.Assertions.assert_true
      (reporter,
       selection = 0 and then
       change = Guiyom.Protocol.Indexed_Selection.Semantic_Change,
       "Model shrink must clear an invalid selection without guessing " &
       "identity.");
  end test_revalidation_clears_invalid_selection;

  procedure test_revalidation_preserves_valid_selection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    selection : Natural := 3;
    change    : Guiyom.Protocol.Indexed_Selection.Change_Kind;
  begin
    Guiyom.Protocol.Indexed_Selection.commit_revalidate_locked
      (selection  => selection,
       item_count => 3,
       change     => change);

    Clair.Test.Assertions.assert_true
      (reporter,
       selection = 3 and then
       change = Guiyom.Protocol.Indexed_Selection.No_Change,
       "Revalidation must preserve a still-valid selection.");
  end test_revalidation_preserves_valid_selection;

  procedure test_splice_shift_is_ordinal_only
    (reporter : in out Clair.Test.Reporter.Context)
  is
    splice : constant Guiyom.Protocol.Indexed_Items.Splice :=
      Guiyom.Protocol.Indexed_Items.make_splice
        (after_count   => 4,
         position      => 1,
         removed_count => 0,
         added_count   => 1);
    selection : Natural := 2;
    change    : Guiyom.Protocol.Indexed_Selection.Change_Kind;
  begin
    Guiyom.Protocol.Indexed_Selection.commit_splice_locked
      (selection => selection,
       splice    => splice,
       change    => change);

    Clair.Test.Assertions.assert_true
      (reporter,
       selection = 3 and then
       change = Guiyom.Protocol.Indexed_Selection.Ordinal_Only,
       "A surviving selected item may move without semantic selection change.");
  end test_splice_shift_is_ordinal_only;

  procedure test_splice_removal_is_semantic_change
    (reporter : in out Clair.Test.Reporter.Context)
  is
    splice : constant Guiyom.Protocol.Indexed_Items.Splice :=
      Guiyom.Protocol.Indexed_Items.make_splice
        (after_count   => 2,
         position      => 2,
         removed_count => 1,
         added_count   => 0);
    selection : Natural := 2;
    change    : Guiyom.Protocol.Indexed_Selection.Change_Kind;
  begin
    Guiyom.Protocol.Indexed_Selection.commit_splice_locked
      (selection => selection,
       splice    => splice,
       change    => change);

    Clair.Test.Assertions.assert_true
      (reporter,
       selection = 0 and then
       change = Guiyom.Protocol.Indexed_Selection.Semantic_Change,
       "Removing the selected item must clear semantic selection.");
  end test_splice_removal_is_semantic_change;

  procedure test_no_selection_survives_splice
    (reporter : in out Clair.Test.Reporter.Context)
  is
    splice : constant Guiyom.Protocol.Indexed_Items.Splice :=
      Guiyom.Protocol.Indexed_Items.make_splice
        (after_count   => 3,
         position      => 1,
         removed_count => 0,
         added_count   => 1);
    selection : Natural := 0;
    change    : Guiyom.Protocol.Indexed_Selection.Change_Kind;
  begin
    Guiyom.Protocol.Indexed_Selection.commit_splice_locked
      (selection => selection,
       splice    => splice,
       change    => change);

    Clair.Test.Assertions.assert_true
      (reporter,
       selection = 0 and then
       change = Guiyom.Protocol.Indexed_Selection.No_Change,
       "No-selection state must remain stable across model splices.");
  end test_no_selection_survives_splice;

  procedure test_invalid_splice_selection_is_transactional
    (reporter : in out Clair.Test.Reporter.Context)
  is
    splice : constant Guiyom.Protocol.Indexed_Items.Splice :=
      Guiyom.Protocol.Indexed_Items.make_splice
        (after_count   => 2,
         position      => 1,
         removed_count => 0,
         added_count   => 0);
    selection    : Natural := 3;
    change       : Guiyom.Protocol.Indexed_Selection.Change_Kind :=
      Guiyom.Protocol.Indexed_Selection.No_Change;
    raised_error : Boolean := False;
  begin
    begin
      Guiyom.Protocol.Indexed_Selection.commit_splice_locked
        (selection => selection,
         splice    => splice,
         change    => change);
    exception
      when Program_Error =>
        raised_error := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       raised_error and then selection = 3,
       "Splice commit must reject stale selection before mutation.");
  end test_invalid_splice_selection_is_transactional;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Indexed selection direct request changes semantics",
       test_direct_request_changes_semantic_selection'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Indexed selection repeated request is a no-op",
       test_repeated_request_is_no_change'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Indexed selection rejects invalid direct request",
       test_invalid_request_is_transactional'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Indexed selection does not hide stale state",
       test_invalid_current_selection_is_not_hidden'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Indexed selection revalidation clears stale selection",
       test_revalidation_clears_invalid_selection'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Indexed selection revalidation preserves valid selection",
       test_revalidation_preserves_valid_selection'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Indexed selection splice shift is ordinal only",
       test_splice_shift_is_ordinal_only'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Indexed selection splice removal changes semantics",
       test_splice_removal_is_semantic_change'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Indexed no-selection survives splice",
       test_no_selection_survives_splice'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Indexed selection rejects stale splice state",
       test_invalid_splice_selection_is_transactional'access);
  end run;

end Tests.Protocol_Indexed_Selection;

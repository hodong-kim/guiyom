-- ============================================================================
-- tests-text_document_piece_tree.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers.Vectors;
with Interfaces;
with Clair.Test.Assertions;
with Guiyom.Text_Document_Piece_Tree;

package body Tests.Text_Document_Piece_Tree is

  package Tree renames Guiyom.Text_Document_Piece_Tree;

  use type Tree.Offset;
  use type Tree.Backing_Id;
  use type Tree.Backing_Kind;

  SOURCE : constant Tree.Backing_Id := 1;

  function source_piece
    (offset : Tree.Offset;
     length : Tree.Offset)
  return Tree.Piece is
    (Tree.make_piece
       (Tree.Source_Backing, SOURCE, offset, length));

  function edit_piece
    (backing : Tree.Backing_Id;
     offset  : Tree.Offset;
     length  : Tree.Offset)
  return Tree.Piece is
    (Tree.make_piece
       (Tree.Edit_Backing, backing, offset, length));

  procedure assert_lookup
    (reporter        : in out Clair.Test.Reporter.Context;
     context         : Tree.Context;
     position        : Tree.Offset;
     expected_start  : Tree.Offset;
     expected_kind   : Tree.Backing_Kind;
     expected_backing : Tree.Backing_Id;
     expected_offset : Tree.Offset;
     message         : String)
  is
    found : Boolean;
    start : Tree.Offset;
    value : Tree.Piece;
  begin
    Tree.lookup (context, position, found, start, value);
    Clair.Test.Assertions.assert_true
      (reporter,
       found and then start = expected_start and then
       Tree.get_kind (value) = expected_kind and then
       Tree.get_backing (value) = expected_backing and then
       Tree.get_backing_offset (value) = expected_offset,
       message);
  end assert_lookup;

  function logarithmic_height_bound (count : Natural) return Natural
  is
    power : Natural := 1;
    bits  : Natural := 0;
  begin
    while power < count loop
      if power > Natural'Last / 2 then
        return Natural'Last;
      end if;
      power := power * 2;
      bits := bits + 1;
    end loop;
    return 2 * bits + 1;
  end logarithmic_height_bound;

  procedure test_empty_and_4tib_lookup
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context  : Tree.Context;
    found    : Boolean;
    start    : Tree.Offset;
    value    : Tree.Piece;
    four_tib : constant Tree.Offset := 2 ** 42;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Tree.is_empty (context) and then Tree.extent (context) = 0 and then
       Tree.piece_count (context) = 0 and then Tree.is_valid (context),
       "Default Text_Document piece tree must be empty and valid.");

    Tree.initialize (context, source_piece (0, four_tib));
    Clair.Test.Assertions.assert_true
      (reporter,
       not Tree.is_empty (context) and then
       Tree.extent (context) = four_tib and then
       Tree.piece_count (context) = 1 and then Tree.is_valid (context),
       "One source piece must represent a 4 TiB document without subdivision.");

    assert_lookup
      (reporter, context, 0, 0, Tree.Source_Backing, SOURCE, 0,
       "Lookup at document start must resolve the source piece.");
    assert_lookup
      (reporter, context, 2 ** 32, 0, Tree.Source_Backing, SOURCE, 0,
       "Lookup at 4 GiB must remain inside the same 64-bit source piece.");
    assert_lookup
      (reporter, context, four_tib - 1, 0,
       Tree.Source_Backing, SOURCE, 0,
       "Lookup at the last 4 TiB byte must remain representable.");

    Tree.lookup (context, four_tib, found, start, value);
    Clair.Test.Assertions.assert_true
      (reporter,
       not found and then Tree.is_empty (value),
       "Lookup at the exclusive document end must not resolve a piece.");
  end test_empty_and_4tib_lookup;

  procedure test_replace_across_4gib_boundary
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context   : Tree.Context;
    four_tib  : constant Tree.Offset := 2 ** 42;
    boundary  : constant Tree.Offset := 2 ** 32;
    edit      : constant Tree.Piece := edit_piece (2, 0, 5);
  begin
    Tree.initialize (context, source_piece (0, four_tib));
    Tree.replace
      (context,
       start          => boundary,
       removed_length => 3,
       replacement    => edit);

    Clair.Test.Assertions.assert_true
      (reporter,
       Tree.extent (context) = four_tib + 2 and then
       Tree.piece_count (context) = 3 and then Tree.is_valid (context),
       "Replacement across 4 GiB must update only piece metadata and extent.");

    assert_lookup
      (reporter, context, boundary - 1, 0,
       Tree.Source_Backing, SOURCE, 0,
       "Byte before the 4 GiB edit must remain source-backed.");
    assert_lookup
      (reporter, context, boundary, boundary,
       Tree.Edit_Backing, 2, 0,
       "Replacement bytes must occupy the global 4 GiB position.");
    assert_lookup
      (reporter, context, boundary + 4, boundary,
       Tree.Edit_Backing, 2, 0,
       "Replacement tail must remain in the same immutable edit span.");
    assert_lookup
      (reporter, context, boundary + 5, boundary + 5,
       Tree.Source_Backing, SOURCE, boundary + 3,
       "Source suffix must resume at its original backing offset.");
  end test_replace_across_4gib_boundary;

  procedure test_insert_delete_recoalesces_source
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Tree.Context;
  begin
    Tree.initialize (context, source_piece (0, 100));
    Tree.replace
      (context, start => 50, removed_length => 0,
       replacement => edit_piece (2, 0, 3));

    Clair.Test.Assertions.assert_true
      (reporter,
       Tree.extent (context) = 103 and then
       Tree.piece_count (context) = 3 and then Tree.is_valid (context),
       "Insertion must split source metadata around one edit piece.");

    Tree.replace
      (context, start => 50, removed_length => 3,
       replacement => Tree.NO_PIECE);

    Clair.Test.Assertions.assert_true
      (reporter,
       Tree.extent (context) = 100 and then
       Tree.piece_count (context) = 1 and then Tree.is_valid (context),
       "Deleting an insertion must coalesce contiguous source spans again.");
    assert_lookup
      (reporter, context, 99, 0, Tree.Source_Backing, SOURCE, 0,
       "Recoalesced source piece must recover the original backing range.");
  end test_insert_delete_recoalesces_source;

  procedure test_invalid_ranges_are_non_mutating
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context       : Tree.Context;
    rejected      : Boolean := False;
    before_extent : Tree.Offset;
    before_count  : Natural;
  begin
    Tree.initialize (context, source_piece (0, 100));
    before_extent := Tree.extent (context);
    before_count := Tree.piece_count (context);

    begin
      Tree.replace (context, 101, 0, edit_piece (2, 0, 1));
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then Tree.extent (context) = before_extent and then
       Tree.piece_count (context) = before_count and then
       Tree.is_valid (context),
       "Out-of-range insertion must fail before piece-tree mutation.");

    rejected := False;
    begin
      Tree.replace (context, 90, 11, Tree.NO_PIECE);
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then Tree.extent (context) = before_extent and then
       Tree.piece_count (context) = before_count and then
       Tree.is_valid (context),
       "Out-of-range deletion must fail before piece-tree mutation.");

    rejected := False;
    begin
      declare
        ignored : constant Tree.Piece :=
          Tree.make_piece (Tree.Source_Backing, Tree.NO_BACKING, 0, 1);
        pragma Unreferenced (ignored);
      begin
        null;
      end;
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected,
       "Piece construction must reject missing backing identity.");

    rejected := False;
    begin
      declare
        ignored : constant Tree.Piece :=
          Tree.make_piece
            (Tree.Source_Backing, SOURCE, Tree.Offset'Last, 1);
        pragma Unreferenced (ignored);
      begin
        null;
      end;
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected,
       "Piece construction must reject backing-range overflow.");
  end test_invalid_ranges_are_non_mutating;

  procedure test_document_extent_overflow_is_non_mutating
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context  : Tree.Context;
    rejected : Boolean := False;
    initial  : constant Tree.Offset := Tree.Offset'Last - 10;
  begin
    Tree.initialize (context, source_piece (0, initial));

    begin
      Tree.replace
        (context, start => 0, removed_length => 0,
         replacement => edit_piece (2, 0, 20));
    exception
      when Constraint_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then Tree.extent (context) = initial and then
       Tree.piece_count (context) = 1 and then Tree.is_valid (context),
       "Document extent overflow must be rejected before structural mutation.");
  end test_document_extent_overflow_is_non_mutating;

  procedure test_fragmentation_stays_balanced
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context    : Tree.Context;
    insertions : constant Positive := 4_096;
    base_size  : constant Tree.Offset := 1_048_576;
  begin
    Tree.initialize (context, source_piece (0, base_size));

    for iteration in 1 .. insertions loop
      Tree.replace
        (context,
         start          => 1,
         removed_length => 0,
         replacement    => edit_piece
           (Tree.Backing_Id(100 + iteration), 0, 1));
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       Tree.extent (context) = base_size + Tree.Offset(insertions) and then
       Tree.piece_count (context) = insertions + 2 and then
       Tree.is_valid (context),
       "Thousands of fragmented inserts must preserve AVL and " &
       "aggregate invariants.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Tree.tree_height (context) <=
         logarithmic_height_bound (Tree.piece_count (context) + 1),
       "Fragmented piece-tree height must remain logarithmic, not list-like.");

    assert_lookup
      (reporter, context, 0, 0, Tree.Source_Backing, SOURCE, 0,
       "Fragmentation must preserve the source prefix.");
    assert_lookup
      (reporter, context, Tree.extent (context) - 1,
       Tree.Offset(insertions + 1), Tree.Source_Backing, SOURCE, 1,
       "Fragmentation must preserve the source suffix without " &
       "scanning history.");
  end test_fragmentation_stays_balanced;

  procedure test_deterministic_model_stress
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Cell is record
      kind    : Tree.Backing_Kind;
      backing : Tree.Backing_Id;
      offset  : Tree.Offset;
    end record;

    package Cell_Vectors is new Ada.Containers.Vectors
      (Index_Type   => Natural,
       Element_Type => Cell);

    context      : Tree.Context;
    model        : Cell_Vectors.Vector;
    state        : Interfaces.Unsigned_64 := 16#D1CE_BA5E_0123_4567#;
    next_backing : Tree.Backing_Id := 2;
    iterations   : constant Positive := 2_000;
    initial_size : constant Positive := 64;

    function next_value return Interfaces.Unsigned_64 is
    begin
      state := state * 6_364_136_223_846_793_005 +
        1_442_695_040_888_963_407;
      return state;
    end next_value;

    function pick (maximum : Natural) return Natural is
    begin
      if maximum = 0 then
        return 0;
      end if;
      return Natural
        (next_value mod Interfaces.Unsigned_64(maximum + 1));
    end pick;

    procedure require
      (condition : Boolean;
       message   : String) is
    begin
      if not condition then
        raise Program_Error with message;
      end if;
    end require;

    procedure check_model is
      found         : Boolean;
      piece_start   : Tree.Offset;
      value         : Tree.Piece;
      expected      : Cell;
      actual_offset : Tree.Offset;
    begin
      require
        (Tree.extent (context) = Tree.Offset(model.length),
         "Piece-tree extent disagrees with deterministic linear model.");
      require
        (Tree.is_valid (context),
         "Piece-tree AVL invariant failed under deterministic model stress.");

      if model.is_empty then
        require
          (Tree.is_empty (context),
           "Empty deterministic model must have an empty piece tree.");
        return;
      end if;

      for index in model.first_index .. model.last_index loop
        Tree.lookup
          (context, Tree.Offset(index), found, piece_start, value);
        require (found, "Piece-tree lookup missed a model position.");
        expected := model(index);
        actual_offset := Tree.get_backing_offset (value) +
          (Tree.Offset(index) - piece_start);
        require
          (Tree.get_kind (value) = expected.kind and then
           Tree.get_backing (value) = expected.backing and then
           actual_offset = expected.offset,
           "Piece-tree lookup mapping disagrees with deterministic model.");
      end loop;
    end check_model;

    procedure model_replace
      (start       : Natural;
       remove      : Natural;
       insert_size : Natural;
       backing     : Tree.Backing_Id) is
    begin
      if remove > 0 then
        model.delete
          (Index => start,
           Count => Ada.Containers.Count_Type(remove));
      end if;

      if insert_size > 0 then
        for position in reverse 0 .. insert_size - 1 loop
          model.insert
            (Before   => start,
             New_Item => Cell'(kind    => Tree.Edit_Backing,
                               backing => backing,
                               offset  => Tree.Offset(position)));
        end loop;
      end if;
    end model_replace;
  begin
    Tree.initialize
      (context, source_piece (0, Tree.Offset(initial_size)));
    for position in 0 .. initial_size - 1 loop
      model.append
        (Cell'(kind    => Tree.Source_Backing,
               backing => SOURCE,
               offset  => Tree.Offset(position)));
    end loop;
    check_model;

    for iteration in 1 .. iterations loop
      declare
        length      : constant Natural := Natural(model.length);
        start       : constant Natural := pick (length);
        max_remove  : constant Natural :=
          Natural'min (4, length - start);
        remove      : constant Natural := pick (max_remove);
        insert_size : constant Natural := pick (4);
        replacement : Tree.Piece := Tree.NO_PIECE;
        backing     : Tree.Backing_Id := Tree.NO_BACKING;
      begin
        if insert_size > 0 then
          backing := next_backing;
          next_backing := next_backing + 1;
          replacement := edit_piece
            (backing, 0, Tree.Offset(insert_size));
        end if;

        Tree.replace
          (context,
           start          => Tree.Offset(start),
           removed_length => Tree.Offset(remove),
           replacement    => replacement);
        model_replace (start, remove, insert_size, backing);
        check_model;
      end;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       Tree.is_valid (context),
       "Deterministic replacement model must preserve final AVL validity.");
  end test_deterministic_model_stress;

  procedure test_edit_backing_survives_split_and_delete
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context     : Tree.Context;
    found       : Boolean;
    piece_start : Tree.Offset;
    value       : Tree.Piece;
    first_bytes : String (1 .. 2);
    last_bytes  : String (1 .. 2);
  begin
    Tree.initialize (context, Tree.make_edit_piece (2, "abcdef"));
    Tree.replace (context, 2, 2, Tree.NO_PIECE);

    Tree.lookup (context, 0, found, piece_start, value);
    if found then
      Tree.read_edit
        (value, Tree.get_backing_offset (value), first_bytes);
    end if;
    Clair.Test.Assertions.assert_true
      (reporter,
       found and then piece_start = 0 and then first_bytes = "ab" and then
       Tree.piece_count (context) = 2 and then Tree.is_valid (context),
       "Split edit pieces must retain their shared immutable backing.");

    Tree.lookup (context, 2, found, piece_start, value);
    if found then
      Tree.read_edit
        (value, Tree.get_backing_offset (value), last_bytes);
    end if;
    Clair.Test.Assertions.assert_true
      (reporter,
       found and then piece_start = 2 and then last_bytes = "ef",
       "The edit suffix must survive deletion of the middle backing range.");

    Tree.replace (context, 0, 2, Tree.NO_PIECE);
    Tree.lookup (context, 0, found, piece_start, value);
    if found then
      Tree.read_edit
        (value, Tree.get_backing_offset (value), last_bytes);
    end if;
    Clair.Test.Assertions.assert_true
      (reporter,
       found and then last_bytes = "ef" and then
       Tree.piece_count (context) = 1 and then Tree.is_valid (context),
       "Deleting one split piece must not retire backing used by its sibling.");

    Tree.replace (context, 0, 2, Tree.NO_PIECE);
    Clair.Test.Assertions.assert_true
      (reporter,
       Tree.is_empty (context) and then Tree.is_valid (context),
       "Deleting the last edit piece must leave an empty valid tree.");
  end test_edit_backing_survives_split_and_delete;

  procedure test_replace_many_prevalidates_all_ranges
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context  : Tree.Context;
    values   : Tree.Replacement_Array (1 .. 2);
    rejected : Boolean := False;
  begin
    Tree.initialize (context, source_piece (0, 100));
    values (1) := Tree.make_replacement
      (10, 0, edit_piece (2, 0, 3));
    values (2) := Tree.make_replacement
      (999, 0, edit_piece (3, 0, 1));

    begin
      Tree.replace_many (context, values);
    exception
      when Constraint_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then Tree.extent (context) = 100 and then
       Tree.piece_count (context) = 1 and then Tree.is_valid (context),
       "A later invalid replacement must reject the whole batch before mutation.");
  end test_replace_many_prevalidates_all_ranges;

  procedure test_reserved_batch_defers_mutation_and_cleanup
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context     : Tree.Context;
    values      : Tree.Replacement_Array (1 .. 2);
    reservation : Tree.Batch_Reservation;
  begin
    Tree.initialize (context, source_piece (0, 100));
    values (1) := Tree.make_replacement
      (10, 5, Tree.make_edit_piece (2, "XYZ"));
    values (2) := Tree.make_replacement
      (50, 0, Tree.make_edit_piece (3, "Q"));

    Tree.prepare_replace_many (values, reservation);
    Clair.Test.Assertions.assert_true
      (reporter,
       Tree.extent (context) = 100 and then
       Tree.piece_count (context) = 1 and then
       Tree.is_valid (context),
       "Preparing a replacement batch must not mutate the authoritative tree.");

    Tree.commit_replace_many (context, values, reservation);
    Clair.Test.Assertions.assert_true
      (reporter,
       Tree.extent (context) = 99 and then
       Tree.is_valid (context),
       "Reserved batch commit must publish the complete bounded replacement set.");

    assert_lookup
      (reporter, context, 10, 10,
       Tree.Edit_Backing, 2, 0,
       "Reserved batch commit must publish the first edit backing.");
    assert_lookup
      (reporter, context, 50, 50,
       Tree.Edit_Backing, 3, 0,
       "Reserved batch commit must publish the sequential insertion.");
  end test_reserved_batch_defers_mutation_and_cleanup;

  procedure test_whole_range_delete
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context  : Tree.Context;
    four_tib : constant Tree.Offset := 2 ** 42;
  begin
    Tree.initialize (context, source_piece (0, four_tib));
    Tree.replace (context, 0, four_tib, Tree.NO_PIECE);

    Clair.Test.Assertions.assert_true
      (reporter,
       Tree.is_empty (context) and then Tree.extent (context) = 0 and then
       Tree.piece_count (context) = 0 and then Tree.is_valid (context),
       "Deleting one 4 TiB source span must produce an empty valid tree.");
  end test_whole_range_delete;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document piece tree empty and 4 TiB lookup",
       test_empty_and_4tib_lookup'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document piece tree replace across 4 GiB",
       test_replace_across_4gib_boundary'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document piece tree source recoalescing",
       test_insert_delete_recoalesces_source'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document piece tree invalid ranges are transactional",
       test_invalid_ranges_are_non_mutating'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document piece tree extent overflow is transactional",
       test_document_extent_overflow_is_non_mutating'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document piece tree fragmentation remains balanced",
       test_fragmentation_stays_balanced'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document piece tree deterministic model stress",
       test_deterministic_model_stress'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document edit backing split lifetime",
       test_edit_backing_survives_split_and_delete'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document piece tree batch prevalidation",
       test_replace_many_prevalidates_all_ranges'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document piece tree reserved batch publication",
       test_reserved_batch_defers_mutation_and_cleanup'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document piece tree whole-range delete",
       test_whole_range_delete'access);
  end run;

end Tests.Text_Document_Piece_Tree;

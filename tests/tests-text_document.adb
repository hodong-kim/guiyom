-- ============================================================================
-- tests-text_document.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;
with Clair.Test.Assertions;
with Guiyom.Text_Document;
with Guiyom.Text_Document.Tester;

package body Tests.Text_Document is

  package Document renames Guiyom.Text_Document;
  package Tester renames Guiyom.Text_Document.Tester;
  package UString renames Ada.Strings.Unbounded;

  use type Document.Offset;
  use type Document.Status;

  FOUR_TIB : constant Document.Offset := 2 ** 42;

  procedure test_open_does_not_read_source
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context  : Document.Context;
    hold     : Document.Hold;
    data     : UString.Unbounded_String;
    next     : Document.Offset;
    revision : Document.Revision;
    complete : Boolean;
    result   : Document.Status;
  begin
    Tester.open_synthetic
      (context, FOUR_TIB, "ABCD", True, result);
    Document.acquire_hold (context, hold, result);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then Document.is_open (context) and then
       Document.is_active (hold) and then
       Document.extent (hold) = FOUR_TIB and then
       Document.current_revision (hold) = Document.INITIAL_REVISION,
       "Opening a 4 TiB source must not read, validate, or index its bytes.");

    Document.read
      (hold, 0, 1, data, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Io_Failure and then UString.Length (data) = 0 and then
       next = 0 and then not complete and then
       revision = Document.INITIAL_REVISION,
       "The synthetic read failure must occur only when source bytes " &
       "are read.");

    Document.close (context);
    Document.release (hold);
  end test_open_does_not_read_source;

  procedure test_hold_survives_owner_close
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context   : Document.Context;
    hold      : Document.Hold;
    rejected  : Document.Hold;
    data      : UString.Unbounded_String;
    next      : Document.Offset;
    revision  : Document.Revision;
    complete  : Boolean;
    result    : Document.Status;
  begin
    Tester.open_synthetic
      (context, 8, "ABCDEFGH", False, result);
    Document.acquire_hold (context, hold, result);
    Document.close (context);
    Document.acquire_hold (context, rejected, result);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Closed and then not Document.is_open (context) and then
       Document.is_active (hold) and then not Document.is_active (rejected),
       "Closing the owner must stop new Hold admission without retiring " &
       "admitted Holds.");

    Document.read
      (hold, 0, 8, data, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then complete and then next = 8 and then
       UString.To_String (data) = "ABCDEFGH" and then
       revision = Document.INITIAL_REVISION,
       "An admitted Hold must retain source lifetime after Context close.");
    Document.release (hold);
  end test_hold_survives_owner_close;

  procedure test_retained_hold_derives_after_owner_close
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    first   : Document.Hold;
    second  : Document.Hold;
    data      : UString.Unbounded_String;
    next      : Document.Offset;
    revision  : Document.Revision;
    complete  : Boolean;
    result    : Document.Status;
  begin
    Tester.open_synthetic (context, 4, "ABCD", False, result);
    Document.acquire_hold (context, first, result);
    Document.close (context);
    Document.acquire_hold (first, second, result);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then
       Document.is_active (first) and then Document.is_active (second),
       "An already-admitted Hold must derive a bounded lifetime reference " &
       "after owner admission closes.");

    Document.release (first);
    Document.read
      (second, 0, 4, data, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then complete and then next = 4 and then
       UString.To_String (data) = "ABCD" and then
       revision = Document.INITIAL_REVISION,
       "A derived Hold must independently retain the document after its source " &
       "Hold is released.");
    Document.release (second);
  end test_retained_hold_derives_after_owner_close;

  procedure test_retained_hold_mutates_after_owner_close
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context  : Document.Context;
    hold     : Document.Hold;
    edits    : Document.Edit_Array (1 .. 2);
    data     : UString.Unbounded_String;
    next     : Document.Offset;
    revision : Document.Revision;
    complete : Boolean;
    result   : Document.Status;
  begin
    Tester.open_synthetic (context, 6, "abcdef", False, result);
    Document.acquire_hold (context, hold, result);
    Document.close (context);

    edits (1) :=
      (start_offset => 1,
       end_offset   => 3,
       replacement  => UString.To_Unbounded_String ("XY"));
    edits (2) :=
      (start_offset => 4,
       end_offset   => 4,
       replacement  => UString.To_Unbounded_String ("Z"));
    Document.apply_edits
      (hold, Document.INITIAL_REVISION, edits, result);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then
       Document.current_revision (hold) = Document.INITIAL_REVISION + 1 and then
       Document.is_dirty (hold),
       "An admitted Hold must retain mutation authority after Context close.");

    Document.replace_range
      (hold, Document.INITIAL_REVISION, 0, 1, "Q", result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Stale_Revision and then
       Document.current_revision (hold) = Document.INITIAL_REVISION + 1,
       "A stale retained-Hold mutation must fail without revision advance.");

    Document.read
      (hold, 0, 7, data, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then complete and then next = 7 and then
       UString.To_String (data) = "aXYdZef" and then
       revision = Document.INITIAL_REVISION + 1 and then
       Tester.tree_is_valid (hold),
       "Retained-Hold edits must preserve atomic ordered document semantics.");

    Document.release (hold);
  end test_retained_hold_mutates_after_owner_close;

  procedure test_read_byte_budget_and_continuation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context  : Document.Context;
    hold     : Document.Hold;
    data     : UString.Unbounded_String;
    next     : Document.Offset;
    revision : Document.Revision;
    complete : Boolean;
    result   : Document.Status;
    total    : constant Document.Offset := Document.MAX_READ_BYTES + 257;
  begin
    Tester.open_synthetic (context, total, "x", False, result);
    Document.acquire_hold (context, hold, result);

    Document.read
      (hold, 0, total, data, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then not complete and then
       Document.Offset (UString.Length (data)) =
         Document.MAX_READ_BYTES and then
       next = Document.MAX_READ_BYTES and then
       revision = Document.INITIAL_REVISION,
       "One source read must stop exactly at the one-MiB byte budget.");

    Document.read
      (hold, next, total - next, data, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then complete and then
       next = total and then
       UString.Length (data) = 257,
       "A caller must be able to continue a byte-budgeted read from " &
       "next_offset.");

    Document.close (context);
    Document.release (hold);
  end test_read_byte_budget_and_continuation;

  procedure test_read_span_budget_and_continuation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context        : Document.Context;
    hold           : Document.Hold;
    data           : UString.Unbounded_String;
    next           : Document.Offset;
    revision       : Document.Revision;
    complete       : Boolean;
    result         : Document.Status;
    output_bytes   : Natural;
    span_count     : Natural;
    plan_next      : Document.Offset;
    plan_complete  : Boolean;
    plan_revision  : Document.Revision;
    source_size    : constant Document.Offset := 4_096;
    fragmented     : constant Natural := 300;
  begin
    Tester.open_synthetic
      (context, source_size, "0123456789ABCDEF", False, result);
    for index in 0 .. fragmented - 1 loop
      Tester.remap_source
        (context,
         Document.Offset (index),
         1,
         1_000 + Document.Offset (index * 2),
         1);
    end loop;
    Document.acquire_hold (context, hold, result);

    Tester.read_plan_metrics
      (hold,
       0,
       Document.Offset (fragmented),
       output_bytes,
       span_count,
       plan_next,
       plan_complete,
       plan_revision,
       result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then
       output_bytes = Document.MAX_READ_SPANS and then
       span_count = Document.MAX_READ_SPANS and then
       plan_next = Document.Offset (Document.MAX_READ_SPANS) and then
       not plan_complete and then
       plan_revision = Document.INITIAL_REVISION and then
       Tester.tree_is_valid (hold),
       "One plan must stop at 256 spans even when its byte budget is " &
       "not exhausted.");

    Document.read
      (hold, 0, Document.Offset (fragmented),
       data, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then not complete and then
       UString.Length (data) = Document.MAX_READ_SPANS and then
       next = Document.Offset (Document.MAX_READ_SPANS),
       "The public read path must honor the same 256-span plan boundary.");

    Document.read
      (hold,
       next,
       Document.Offset (fragmented) - next,
       data,
       next,
       revision,
       complete,
       result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then complete and then
       next = Document.Offset (fragmented) and then
       UString.Length (data) = fragmented - Document.MAX_READ_SPANS,
       "A fragmented read must continue from the exact span-budget boundary.");

    Document.close (context);
    Document.release (hold);
  end test_read_span_budget_and_continuation;

  procedure test_read_failures_publish_no_partial_data
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context  : Document.Context;
    hold     : Document.Hold;
    data     : UString.Unbounded_String;
    next     : Document.Offset;
    revision : Document.Revision;
    complete : Boolean;
    result   : Document.Status;
  begin
    Tester.open_synthetic (context, 16, "AB", False, result);
    Document.acquire_hold (context, hold, result);
    data := UString.To_Unbounded_String ("stale");
    Document.read
      (hold, 15, 2, data, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Invalid_Range and then
       UString.Length (data) = 0 and then
       next = 15 and then not complete and then
       revision = Document.INITIAL_REVISION,
       "An invalid read range must publish no stale or partial data.");
    Document.close (context);
    Document.release (hold);

    Tester.open_synthetic (context, 16, "AB", True, result);
    Document.acquire_hold (context, hold, result);
    data := UString.To_Unbounded_String ("stale");
    Document.read
      (hold, 3, 8, data, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Io_Failure and then UString.Length (data) = 0 and then
       next = 3 and then not complete and then
       revision = Document.INITIAL_REVISION,
       "A source I/O failure must publish no partial materialization.");
    Document.close (context);
    Document.release (hold);
  end test_read_failures_publish_no_partial_data;

  procedure test_utf8_scalar_boundaries
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context  : Document.Context;
    hold     : Document.Hold;
    result   : Document.Status;
    revision : Document.Revision;
    boundary : Boolean;
    text     : constant String :=
      "A" & Character'Val (16#C3#) & Character'Val (16#A9#) &
      Character'Val (16#E2#) & Character'Val (16#82#) &
      Character'Val (16#AC#) & Character'Val (16#F0#) &
      Character'Val (16#9F#) & Character'Val (16#98#) &
      Character'Val (16#80#) & "Z";

    procedure check
      (position : Document.Offset;
       expected : Boolean;
       message  : String) is
    begin
      Document.validate_scalar_boundary
        (hold, position, boundary, revision, result);
      Clair.Test.Assertions.assert_true
        (reporter,
         result = Document.Success and then boundary = expected and then
         revision = Document.INITIAL_REVISION,
         message);
    end check;
  begin
    Tester.open_synthetic
      (context, Document.Offset (text'Length), text, False, result);
    Document.acquire_hold (context, hold, result);

    check (0, True, "UTF-8 document start must be a scalar boundary.");
    check (1, True, "Boundary before a two-byte scalar must be accepted.");
    check (2, False, "The second byte of a two-byte scalar is not a boundary.");
    check (3, True, "Boundary after a two-byte scalar must be accepted.");
    check
      (4, False,
       "A continuation byte inside a three-byte scalar is not a boundary.");
    check (5, False, "The final continuation byte is not a boundary.");
    check (6, True, "Boundary before a four-byte scalar must be accepted.");
    check (7, False, "A four-byte scalar continuation is not a boundary.");
    check
      (9, False,
       "The final four-byte scalar continuation is not a boundary.");
    check (10, True, "Boundary after a four-byte scalar must be accepted.");
    check
      (11, True,
       "Document end must be a scalar boundary after valid UTF-8.");

    Document.close (context);
    Document.release (hold);
  end test_utf8_scalar_boundaries;

  procedure test_invalid_utf8_is_explicit
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check_invalid
      (bytes   : String;
       message : String)
    is
      context  : Document.Context;
      hold     : Document.Hold;
      result   : Document.Status;
      revision : Document.Revision;
      boundary : Boolean;
    begin
      Tester.open_synthetic
        (context, Document.Offset (bytes'Length), bytes, False, result);
      Document.acquire_hold (context, hold, result);
      Document.validate_scalar_boundary
        (hold, 0, boundary, revision, result);
      Clair.Test.Assertions.assert_true
        (reporter,
         result = Document.Invalid_UTF8 and then not boundary and then
         revision = Document.INITIAL_REVISION,
         message);
      Document.close (context);
      Document.release (hold);
    end check_invalid;
  begin
    check_invalid
      (Character'Val (16#C0#) & Character'Val (16#80#),
       "Overlong UTF-8 must be rejected when its source range is consumed.");
    check_invalid
      (Character'Val (16#ED#) & Character'Val (16#A0#) &
       Character'Val (16#80#),
       "UTF-8 surrogate encoding must be rejected explicitly.");
    check_invalid
      (Character'Val (16#E2#) & Character'Val (16#82#),
       "A truncated UTF-8 scalar at source end must be rejected explicitly.");
    check_invalid
      (String'(1 => Character'Val (16#80#)),
       "A stray UTF-8 continuation byte must be rejected explicitly.");
  end test_invalid_utf8_is_explicit;

  procedure test_empty_source
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context  : Document.Context;
    hold     : Document.Hold;
    data     : UString.Unbounded_String;
    next     : Document.Offset;
    revision : Document.Revision;
    complete : Boolean;
    boundary : Boolean;
    result   : Document.Status;
  begin
    Tester.open_synthetic (context, 0, "x", False, result);
    Document.acquire_hold (context, hold, result);
    Document.read
      (hold, 0, 0, data, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then complete and then next = 0 and then
       UString.Length (data) = 0 and then Document.extent (hold) = 0,
       "An empty source must open and complete a zero-byte read without " &
       "a piece.");

    Document.validate_scalar_boundary
      (hold, 0, boundary, revision, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then boundary and then
       revision = Document.INITIAL_REVISION,
       "The start/end of an empty document must be a valid scalar boundary.");
    Document.close (context);
    Document.release (hold);
  end test_empty_source;

  procedure test_single_edit_updates_revision_and_dirty
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context  : Document.Context;
    hold     : Document.Hold;
    data     : UString.Unbounded_String;
    next     : Document.Offset;
    revision : Document.Revision;
    complete : Boolean;
    result   : Document.Status;
  begin
    Tester.open_synthetic (context, 6, "abcdef", False, result);
    Document.acquire_hold (context, hold, result);
    Document.replace_range
      (context,
       Document.INITIAL_REVISION,
       2,
       4,
       "XY",
       result);
    Document.read
      (hold, 0, 6, data, next, revision, complete, result);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then complete and then next = 6 and then
       UString.To_String (data) = "abXYef" and then
       revision = Document.INITIAL_REVISION + 1 and then
       Document.current_revision (hold) = Document.INITIAL_REVISION + 1 and then
       Document.is_dirty (hold) and then Tester.tree_is_valid (hold),
       "One range replacement must publish edit bytes, one revision, and dirty state.");

    Document.close (context);
    Document.release (hold);
  end test_single_edit_updates_revision_and_dirty;

  procedure test_prepared_edit_is_non_mutating_and_stale_safe
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context    : Document.Context;
    hold       : Document.Hold;
    edits      : Document.Edit_Array (1 .. 1);
    boundaries : constant Document.Boundary_Array (1 .. 2) := [0, 3];
    prepared   : Document.Prepared_Edits;
    data       : UString.Unbounded_String;
    next       : Document.Offset;
    revision   : Document.Revision;
    complete   : Boolean;
    result        : Document.Status;
    commit_result : Document.Status;
  begin
    Tester.open_synthetic (context, 6, "abcdef", False, result);
    Document.acquire_hold (context, hold, result);
    edits (1) :=
      (start_offset => 1,
       end_offset   => 3,
       replacement  => UString.To_Unbounded_String ("XY"));

    Document.prepare_edits
      (hold, Document.INITIAL_REVISION, edits, boundaries, prepared, result);
    Document.read
      (hold, 0, 6, data, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then
       UString.To_String (data) = "abcdef" and then
       revision = Document.INITIAL_REVISION and then
       not Document.is_dirty (hold),
       "Preparing edits must finish validation/allocation without publishing mutation.");

    Document.replace_range
      (context, Document.INITIAL_REVISION, 0, 1, "Q", result);
    Document.commit_prepared_edits (hold, prepared, commit_result);
    Document.read
      (hold, 0, 6, data, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then
       commit_result = Document.Stale_Revision and then
       UString.To_String (data) = "Qbcdef" and then
       revision = Document.INITIAL_REVISION + 1 and then
       Tester.tree_is_valid (hold),
       "A stale prepared commit must not overwrite a newer document revision.");

    Document.close (context);
    Document.release (hold);
  end test_prepared_edit_is_non_mutating_and_stale_safe;

  procedure test_try_prepared_commit_is_nonblocking
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context    : Document.Context;
    hold       : Document.Hold;
    edits      : Document.Edit_Array (1 .. 1);
    boundaries : constant Document.Boundary_Array (1 .. 2) := [0, 6];
    prepared   : Document.Prepared_Edits;
    result     : Document.Status;
    available  : Boolean := False;
    gate_locked : Boolean := False;
    data       : UString.Unbounded_String;
    next       : Document.Offset;
    revision   : Document.Revision;
    complete   : Boolean;
  begin
    Tester.open_synthetic (context, 6, "abcdef", False, result);
    Document.acquire_hold (context, hold, result);
    edits (1) :=
      (start_offset => 1,
       end_offset   => 3,
       replacement  => UString.To_Unbounded_String ("XY"));
    Document.prepare_edits
      (hold, Document.INITIAL_REVISION, edits, boundaries, prepared, result);

    Tester.lock_data_gate_for_test (context);
    gate_locked := True;
    Document.try_commit_prepared_edits
      (hold, prepared, available, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       not available and then result = Document.Success,
       "Prepared try-commit must return immediately when the document gate is busy.");
    Tester.unlock_data_gate_for_test (context);
    gate_locked := False;

    Document.try_commit_prepared_edits
      (hold, prepared, available, result);
    Document.read
      (hold, 0, 6, data, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       available and then result = Document.Success and then complete and then
       UString.To_String (data) = "aXYdef" and then
       revision = Document.INITIAL_REVISION + 1 and then
       Tester.tree_is_valid (hold),
       "A busy try-commit must preserve the prepared mutation for a later exact commit.");

    Document.close (context);
    Document.release (hold);
  exception
    when others =>
      if gate_locked then
        Tester.unlock_data_gate_for_test (context);
      end if;
      if Document.is_active (hold) then
        Document.release (hold);
      end if;
      Document.close (context);
      raise;
  end test_try_prepared_commit_is_nonblocking;

  procedure test_prepared_edit_validates_post_edit_boundaries
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context    : Document.Context;
    hold       : Document.Hold;
    edits      : Document.Edit_Array (1 .. 1);
    boundaries : constant Document.Boundary_Array (1 .. 1) := [2];
    prepared   : Document.Prepared_Edits;
    result     : Document.Status;
    euro       : constant String :=
      Character'Val (16#E2#) & Character'Val (16#82#) &
      Character'Val (16#AC#);
  begin
    Tester.open_synthetic (context, 2, "ab", False, result);
    Document.acquire_hold (context, hold, result);
    edits (1) :=
      (start_offset => 1,
       end_offset   => 1,
       replacement  => UString.To_Unbounded_String (euro));

    Document.prepare_edits
      (hold, Document.INITIAL_REVISION, edits, boundaries, prepared, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Invalid_Range and then
       Document.current_revision (hold) = Document.INITIAL_REVISION and then
       not Document.is_dirty (hold) and then Tester.tree_is_valid (hold),
       "A required post-edit boundary inside staged UTF-8 must fail before commit.");

    Document.close (context);
    Document.release (hold);
  end test_prepared_edit_validates_post_edit_boundaries;

  procedure test_ordered_edits_publish_once
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context  : Document.Context;
    hold     : Document.Hold;
    edits    : Document.Edit_Array (1 .. 2);
    data     : UString.Unbounded_String;
    next     : Document.Offset;
    revision : Document.Revision;
    complete : Boolean;
    result   : Document.Status;
  begin
    Tester.open_synthetic (context, 6, "abcdef", False, result);
    Document.acquire_hold (context, hold, result);

    edits (1) :=
      (start_offset => 1,
       end_offset   => 3,
       replacement  => UString.To_Unbounded_String ("XY"));
    edits (2) :=
      (start_offset => 3,
       end_offset   => 5,
       replacement  => UString.To_Unbounded_String ("Z"));
    Document.apply_edits
      (context, Document.INITIAL_REVISION, edits, result);
    Document.read
      (hold, 0, 5, data, next, revision, complete, result);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then complete and then next = 5 and then
       UString.To_String (data) = "aXYZf" and then
       revision = Document.INITIAL_REVISION + 1 and then
       Document.current_revision (hold) = Document.INITIAL_REVISION + 1 and then
       Tester.tree_is_valid (hold),
       "Ordered edits must use sequential coordinates and publish one revision.");

    Document.close (context);
    Document.release (hold);
  end test_ordered_edits_publish_once;

  procedure test_ordered_edit_boundaries_follow_split_backing
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context  : Document.Context;
    hold     : Document.Hold;
    edits    : Document.Edit_Array (1 .. 3);
    data     : UString.Unbounded_String;
    next     : Document.Offset;
    revision : Document.Revision;
    complete : Boolean;
    result   : Document.Status;
    euro     : constant String :=
      Character'Val (16#E2#) & Character'Val (16#82#) &
      Character'Val (16#AC#);
  begin
    Tester.open_synthetic (context, 0, "x", False, result);
    Document.acquire_hold (context, hold, result);
    edits (1) :=
      (0, 0, UString.To_Unbounded_String ("A" & euro & "B"));
    edits (2) := (0, 1, UString.Null_Unbounded_String);
    edits (3) := (3, 3, UString.To_Unbounded_String ("X"));
    Document.apply_edits
      (context, Document.INITIAL_REVISION, edits, result);
    Document.read
      (hold, 0, 5, data, next, revision, complete, result);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then complete and then
       UString.To_String (data) = euro & "XB" and then
       revision = Document.INITIAL_REVISION + 1 and then
       Tester.tree_is_valid (hold),
       "Ordered UTF-8 validation must honor a split edit piece backing offset.");

    Document.close (context);
    Document.release (hold);
  end test_ordered_edit_boundaries_follow_split_backing;

  procedure test_edit_rejects_source_scalar_split
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context  : Document.Context;
    hold     : Document.Hold;
    data     : UString.Unbounded_String;
    next     : Document.Offset;
    revision : Document.Revision;
    complete : Boolean;
    result   : Document.Status;
    text     : constant String :=
      "A" & Character'Val (16#C3#) & Character'Val (16#A9#) & "B";
  begin
    Tester.open_synthetic
      (context, Document.Offset (text'Length), text, False, result);
    Document.acquire_hold (context, hold, result);
    Document.replace_range
      (context, Document.INITIAL_REVISION, 2, 2, "X", result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Invalid_Range and then
       Document.current_revision (hold) = Document.INITIAL_REVISION and then
       not Document.is_dirty (hold),
       "An edit boundary inside a source UTF-8 scalar must be rejected.");
    Document.read
      (hold, 0, Document.Offset (text'Length),
       data, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then UString.To_String (data) = text and then
       Tester.tree_is_valid (hold),
       "A rejected scalar-splitting edit must leave source bytes unchanged.");
    Document.close (context);
    Document.release (hold);
  end test_edit_rejects_source_scalar_split;

  procedure test_invalid_transaction_is_non_mutating
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context  : Document.Context;
    hold     : Document.Hold;
    edits    : Document.Edit_Array (1 .. 2);
    bad_utf8 : Document.Edit_Array (1 .. 1);
    data     : UString.Unbounded_String;
    next     : Document.Offset;
    revision : Document.Revision;
    complete : Boolean;
    result   : Document.Status;
  begin
    Tester.open_synthetic (context, 6, "abcdef", False, result);
    Document.acquire_hold (context, hold, result);

    edits (1) :=
      (start_offset => 1,
       end_offset   => 2,
       replacement  => UString.To_Unbounded_String ("Q"));
    edits (2) :=
      (start_offset => 99,
       end_offset   => 99,
       replacement  => UString.To_Unbounded_String ("R"));
    Document.apply_edits
      (context, Document.INITIAL_REVISION, edits, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Invalid_Range and then
       Document.current_revision (hold) = Document.INITIAL_REVISION and then
       not Document.is_dirty (hold),
       "A later invalid edit must reject the complete transaction before publication.");

    bad_utf8 (1) :=
      (start_offset => 0,
       end_offset   => 0,
       replacement  => UString.To_Unbounded_String
         (String'(1 => Character'Val (16#80#))));
    Document.apply_edits
      (context, Document.INITIAL_REVISION, bad_utf8, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Invalid_UTF8 and then
       Document.current_revision (hold) = Document.INITIAL_REVISION,
       "Malformed inserted UTF-8 must be rejected without revision advance.");

    Document.apply_edits (context, 2, bad_utf8, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Stale_Revision,
       "Stale document revision must be rejected before payload publication.");

    Document.read
      (hold, 0, 6, data, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then complete and then
       UString.To_String (data) = "abcdef" and then
       revision = Document.INITIAL_REVISION and then
       Tester.piece_count (hold) = 1 and then Tester.tree_is_valid (hold),
       "Rejected transactions must leave the original document byte-for-byte intact.");

    Document.close (context);
    Document.release (hold);
  end test_invalid_transaction_is_non_mutating;

  procedure test_edit_only_backing_survives_followup_delete
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context  : Document.Context;
    hold     : Document.Hold;
    data     : UString.Unbounded_String;
    next     : Document.Offset;
    revision : Document.Revision;
    complete : Boolean;
    result   : Document.Status;
  begin
    Tester.open_synthetic (context, 0, "x", False, result);
    Document.acquire_hold (context, hold, result);
    Document.replace_range
      (context, Document.INITIAL_REVISION, 0, 0, "abcdef", result);
    Document.replace_range
      (context, Document.INITIAL_REVISION + 1, 2, 4, "", result);
    Document.read
      (hold, 0, 4, data, next, revision, complete, result);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then complete and then
       UString.To_String (data) = "abef" and then
       revision = Document.INITIAL_REVISION + 2 and then
       Tester.tree_is_valid (hold),
       "Split edit pieces must retain immutable backing across later deletion.");

    Document.close (context);
    Document.release (hold);
  end test_edit_only_backing_survives_followup_delete;

  function repeated_text (size : Natural) return UString.Unbounded_String
  is
    result : UString.Unbounded_String;
    chunk  : constant String (1 .. 4_096) := [others => 'x'];
    whole  : constant Natural := size / chunk'Length;
    tail   : constant Natural := size mod chunk'Length;
  begin
    for iteration in 1 .. whole loop
      UString.Append (result, chunk);
    end loop;
    if tail /= 0 then
      UString.Append (result, chunk (1 .. tail));
    end if;
    return result;
  end repeated_text;

  procedure test_concurrent_reads_retain_edit_backing
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    hold    : Document.Hold;
    result  : Document.Status;
    failed  : Boolean := False with Atomic;
  begin
    Tester.open_synthetic (context, 4, "AAAA", False, result);
    Document.acquire_hold (context, hold, result);

    declare
      task Reader;

      task body Reader is
        data     : UString.Unbounded_String;
        next     : Document.Offset;
        revision : Document.Revision;
        complete : Boolean;
        status   : Document.Status;
      begin
        for iteration in 1 .. 512 loop
          Document.read
            (hold, 0, 4, data, next, revision, complete, status);
          if status /= Document.Success or else not complete or else next /= 4 then
            failed := True;
            exit;
          end if;

          if revision mod 2 = 1 then
            if UString.To_String (data) /= "AAAA" then
              failed := True;
              exit;
            end if;
          elsif UString.To_String (data) /= "BBBB" then
            failed := True;
            exit;
          end if;
        end loop;
      exception
        when others =>
          failed := True;
      end Reader;

      expected : Document.Revision := Document.INITIAL_REVISION;
    begin
      for iteration in 1 .. 128 loop
        declare
          next_revision : constant Document.Revision := expected + 1;
          text : constant String :=
            (if next_revision mod 2 = 0 then "BBBB" else "AAAA");
        begin
          Document.replace_range
            (context, expected, 0, 4, text, result);
          if result /= Document.Success then
            failed := True;
            exit;
          end if;
          expected := next_revision;
        end;
      end loop;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       not failed and then Tester.tree_is_valid (hold),
       "Concurrent read plans must retain edit backing deleted by later edits.");
    Document.close (context);
    Document.release (hold);
  end test_concurrent_reads_retain_edit_backing;

  procedure test_transaction_limits_are_non_mutating
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context    : Document.Context;
    hold       : Document.Hold;
    too_many   : Document.Edit_Array (1 .. Document.MAX_TRANSACTION_EDITS + 1);
    too_large  : Document.Edit_Array (1 .. 2);
    data       : UString.Unbounded_String;
    next       : Document.Offset;
    revision   : Document.Revision;
    complete   : Boolean;
    result     : Document.Status;
  begin
    Tester.open_synthetic (context, 3, "abc", False, result);
    Document.acquire_hold (context, hold, result);

    Document.apply_edits
      (context, Document.INITIAL_REVISION, too_many, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Limit_Exceeded and then
       Document.current_revision (hold) = Document.INITIAL_REVISION and then
       not Document.is_dirty (hold),
       "A 65-edit transaction must be rejected before document mutation.");

    too_large (1) :=
      (start_offset => 0,
       end_offset   => 0,
       replacement  => repeated_text (600_000));
    too_large (2) :=
      (start_offset => 0,
       end_offset   => 0,
       replacement  => repeated_text (600_000));
    Document.apply_edits
      (context, Document.INITIAL_REVISION, too_large, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Limit_Exceeded and then
       Document.current_revision (hold) = Document.INITIAL_REVISION and then
       not Document.is_dirty (hold),
       "Aggregate inserted text above one MiB must be rejected atomically.");

    Document.read
      (hold, 0, 3, data, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then complete and then
       UString.To_String (data) = "abc" and then
       revision = Document.INITIAL_REVISION and then
       Tester.piece_count (hold) = 1 and then Tester.tree_is_valid (hold),
       "Transaction-limit failures must leave source bytes and metadata intact.");

    Document.close (context);
    Document.release (hold);
  end test_transaction_limits_are_non_mutating;

  procedure test_revision_overflow_is_non_mutating
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context  : Document.Context;
    hold     : Document.Hold;
    data     : UString.Unbounded_String;
    next     : Document.Offset;
    revision : Document.Revision;
    complete : Boolean;
    result   : Document.Status;
  begin
    Tester.open_synthetic (context, 3, "abc", False, result);
    Document.acquire_hold (context, hold, result);
    Tester.set_revision (context, Document.Revision'Last);
    Document.replace_range
      (context,
       Document.Revision'Last,
       1,
       1,
       "X",
       result);

    Document.read
      (hold, 0, 3, data, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then complete and then
       UString.To_String (data) = "abc" and then
       revision = Document.Revision'Last and then
       not Document.is_dirty (hold) and then Tester.tree_is_valid (hold),
       "Revision overflow must be rejected before root or dirty-state publication.");

    Document.close (context);
    Document.release (hold);
  end test_revision_overflow_is_non_mutating;

  procedure test_large_offset_insert
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context  : Document.Context;
    hold     : Document.Hold;
    data     : UString.Unbounded_String;
    next     : Document.Offset;
    revision : Document.Revision;
    complete : Boolean;
    result   : Document.Status;
    boundary : constant Document.Offset := 2 ** 32;
  begin
    Tester.open_synthetic (context, FOUR_TIB, "A", False, result);
    Document.acquire_hold (context, hold, result);
    Document.replace_range
      (context,
       Document.INITIAL_REVISION,
       boundary,
       boundary,
       "Z",
       result);
    Document.read
      (hold, boundary - 1, 3, data, next, revision, complete, result);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then complete and then
       UString.To_String (data) = "AZA" and then
       Document.extent (hold) = FOUR_TIB + 1 and then
       revision = Document.INITIAL_REVISION + 1 and then
       Tester.tree_is_valid (hold),
       "A 4 GiB-position insert must remain 4 TiB-safe without source scanning.");

    Document.close (context);
    Document.release (hold);
  end test_large_offset_insert;

  procedure test_line_discovery_is_bounded
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context   : Document.Context;
    hold      : Document.Hold;
    anchors   : Document.Line_Anchor_Array;
    count     : Natural;
    next      : Document.Offset;
    revision  : Document.Revision;
    complete  : Boolean;
    result    : Document.Status;
  begin
    Tester.open_synthetic (context, 7, "a" & Character'Val (10) & "b" &
      Character'Val (10) & Character'Val (10) & "cd", False, result);
    Document.acquire_hold (context, hold, result);
    Document.discover_line_starts
      (hold, 0, 7, anchors, count, next, revision, complete, result);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then complete and then next = 7 and then
       count = 3 and then anchors (1) = 2 and then anchors (2) = 4 and then
       anchors (3) = 5 and then revision = Document.INITIAL_REVISION,
       "Line discovery must publish global anchors immediately after LF bytes.");
    Document.close (context);
    Document.release (hold);

    Tester.open_synthetic (context, 1_000, String'(1 => Character'Val (10)),
      False, result);
    Document.acquire_hold (context, hold, result);
    Document.discover_line_starts
      (hold, 0, 1_000, anchors, count, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then not complete and then
       count = Document.MAX_LINE_ANCHORS and then
       next = Document.Offset (Document.MAX_LINE_ANCHORS) and then
       anchors (Document.MAX_LINE_ANCHORS) = next,
       "Line discovery must stop at the bounded anchor publication limit.");
    Document.close (context);
    Document.release (hold);

    Tester.open_synthetic (context, FOUR_TIB, "x", False, result);
    Document.acquire_hold (context, hold, result);
    Document.discover_line_starts
      (hold, 0, FOUR_TIB, anchors, count, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then not complete and then count = 0 and then
       next = Document.MAX_READ_BYTES and then
       revision = Document.INITIAL_REVISION,
       "An extremely long line must advance only one bounded read opportunity.");
    Document.close (context);
    Document.release (hold);
  end test_line_discovery_is_bounded;

  procedure test_previous_line_discovery_is_bounded
    (reporter : in out Clair.Test.Reporter.Context)
  is
    FOUR_GIB : constant Document.Offset := Document.Offset(2 ** 32);
    FOUR_TIB : constant Document.Offset := Document.Offset(2 ** 42);
    context   : Document.Context;
    hold      : Document.Hold;
    anchors   : Document.Line_Anchor_Array;
    count     : Natural;
    next      : Document.Offset;
    revision  : Document.Revision;
    complete  : Boolean;
    result    : Document.Status;

    procedure close_fixture is
    begin
      if Document.is_active (hold) then
        Document.release (hold);
      end if;
      Document.close (context);
    end close_fixture;
  begin
    Tester.open_synthetic
      (context,
       7,
       "a" & Character'Val (10) & "b" & Character'Val (10) &
         Character'Val (10) & "cd",
       False,
       result);
    Document.acquire_hold (context, hold, result);
    Document.discover_previous_line_starts
      (hold, 7, anchors, count, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then complete and then next = 0 and then
       count = 4 and then anchors (1) = 5 and then anchors (2) = 4 and then
       anchors (3) = 2 and then anchors (4) = 0 and then
       revision = Document.INITIAL_REVISION,
       "Backward discovery must publish nearest-first logical line starts including byte zero.");
    close_fixture;

    Tester.open_synthetic
      (context, 1_000, String'(1 => Character'Val (10)), False, result);
    Document.acquire_hold (context, hold, result);
    Document.discover_previous_line_starts
      (hold, 1_000, anchors, count, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then not complete and then
       count = Document.MAX_LINE_ANCHORS and then anchors (1) = 1_000 and then
       anchors (Document.MAX_LINE_ANCHORS) = 745 and then next = 744,
       "Backward discovery must stop at 256 nearest anchors without rescanning the final LF.");
    close_fixture;

    Tester.open_synthetic (context, 2_000, "x", False, result);
    for index in 0 .. 299 loop
      Tester.remap_source
        (context,
         Document.Offset(index),
         1,
         1_000 + Document.Offset(index * 2),
         1);
    end loop;
    Document.acquire_hold (context, hold, result);
    Document.discover_previous_line_starts
      (hold, 300, anchors, count, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then not complete and then count = 0 and then
       next = 44 and then revision = Document.INITIAL_REVISION,
       "Backward discovery must read the suffix nearest the anchor and stop at the 256-span boundary.");
    Document.discover_previous_line_starts
      (hold, next, anchors, count, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then complete and then count = 1 and then
       anchors (1) = 0 and then next = 0,
       "Backward discovery continuation must reach byte zero without a document-global line index.");
    close_fixture;

    Tester.open_synthetic
      (context, FOUR_TIB + 2, "x" & Character'Val (10), False, result);
    Document.acquire_hold (context, hold, result);
    Document.discover_previous_line_starts
      (hold, FOUR_GIB - 1, anchors, count, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then count >= 1 and then
       anchors (1) = FOUR_GIB - 2 and then revision = Document.INITIAL_REVISION,
       "Backward discovery must retain exact 4 GiB-adjacent global offsets.");
    Document.discover_previous_line_starts
      (hold, FOUR_TIB - 1, anchors, count, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then count >= 1 and then
       anchors (1) = FOUR_TIB - 2 and then revision = Document.INITIAL_REVISION,
       "Backward discovery must retain exact 4 TiB-adjacent global offsets.");
    close_fixture;

    declare
      line_start : constant Document.Offset := Document.MAX_READ_BYTES + 257;
    begin
      Tester.open_synthetic
        (context, line_start + 2, "x", False, result);
      Document.replace_range
        (context,
         Document.INITIAL_REVISION,
         line_start - 1,
         line_start,
         String'(1 => Character'Val (10)),
         result);
      Document.acquire_hold (context, hold, result);
      Document.discover_previous_line_starts
        (hold, line_start - 1, anchors, count, next, revision, complete, result);
      Clair.Test.Assertions.assert_true
        (reporter,
         result = Document.Success and then not complete and then count = 0 and then
         next = 256 and then revision = Document.INITIAL_REVISION + 1,
         "A predecessor longer than one MiB must return bounded continuation rather than scan without limit.");
      Document.discover_previous_line_starts
        (hold, next, anchors, count, next, revision, complete, result);
      Clair.Test.Assertions.assert_true
        (reporter,
         result = Document.Success and then complete and then count = 1 and then
         anchors (1) = 0 and then next = 0 and then
         revision = Document.INITIAL_REVISION + 1,
         "Repeating bounded backward discovery must finish an extremely long predecessor without rescanning.");
      close_fixture;
    end;
  exception
    when others =>
      close_fixture;
      raise;
  end test_previous_line_discovery_is_bounded;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document 4 TiB open performs no source read",
       test_open_does_not_read_source'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document Hold survives owner close",
       test_hold_survives_owner_close'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document retained Hold derives after owner close",
       test_retained_hold_derives_after_owner_close'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document retained Hold mutates after owner close",
       test_retained_hold_mutates_after_owner_close'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document read obeys one-MiB byte budget",
       test_read_byte_budget_and_continuation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document read obeys 256-span budget",
       test_read_span_budget_and_continuation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document read failures publish no partial data",
       test_read_failures_publish_no_partial_data'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document validates bounded UTF-8 scalar boundaries",
       test_utf8_scalar_boundaries'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document rejects malformed consumed UTF-8",
       test_invalid_utf8_is_explicit'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document supports empty source",
       test_empty_source'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document single edit revision and dirty state",
       test_single_edit_updates_revision_and_dirty'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document prepared edit is non-mutating and stale-safe",
       test_prepared_edit_is_non_mutating_and_stale_safe'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document prepared try-commit is nonblocking",
       test_try_prepared_commit_is_nonblocking'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document prepared edit validates post-edit boundaries",
       test_prepared_edit_validates_post_edit_boundaries'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document ordered edits publish once",
       test_ordered_edits_publish_once'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document ordered UTF-8 split backing",
       test_ordered_edit_boundaries_follow_split_backing'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document rejects source scalar split",
       test_edit_rejects_source_scalar_split'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document invalid transaction is atomic",
       test_invalid_transaction_is_non_mutating'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document edit backing survives split",
       test_edit_only_backing_survives_followup_delete'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document concurrent edit backing lifetime",
       test_concurrent_reads_retain_edit_backing'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document transaction limits are atomic",
       test_transaction_limits_are_non_mutating'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document revision overflow is atomic",
       test_revision_overflow_is_non_mutating'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document large-offset insert",
       test_large_offset_insert'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document bounded line discovery",
       test_line_discovery_is_bounded'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document bounded previous-line discovery",
       test_previous_line_discovery_is_bounded'access);
  end run;

end Tests.Text_Document;

-- ============================================================================
-- tests-file_dialog_state.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom.File_Dialog_State;

package body Tests.File_Dialog_State is

  package State renames Guiyom.File_Dialog_State;

  use type State.Batch_Result;
  use type State.Entry_Kind;
  use type State.Generation;
  use type State.Listing_State;
  use type State.Native_Path_Kind;

  procedure test_lossless_native_path_values
    (reporter : in out Clair.Test.Reporter.Context)
  is
    posix_bytes : constant String (1 .. 7) :=
      ['/', 'r', 'a', 'w', '/', Character'Val (16#FF#), Character'Val (16#80#)];
    windows_units : constant Wide_String (1 .. 6) :=
      [Wide_Character'Val (16#0043#),
       Wide_Character'Val (16#003A#),
       Wide_Character'Val (16#005C#),
       Wide_Character'Val (16#D800#),
       Wide_Character'Val (16#005C#),
       Wide_Character'Val (16#0078#)];
    posix_path   : constant State.Native_Path := State.make_posix_path (posix_bytes);
    windows_path : constant State.Native_Path := State.make_windows_path (windows_units);
    rejected     : Boolean := False;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       State.kind_of (posix_path) = State.Posix_Bytes and then
       State.posix_bytes_of (posix_path) = posix_bytes and then
       State.storage_bytes (posix_path) = posix_bytes'Length,
       "POSIX path identity must preserve arbitrary non-NUL bytes.");

    Clair.Test.Assertions.assert_true
      (reporter,
       State.kind_of (windows_path) = State.Windows_UTF16 and then
       State.windows_units_of (windows_path) = windows_units and then
       State.storage_bytes (windows_path) = windows_units'Length * 2,
       "Windows path identity must preserve exact UTF-16 code units.");

    begin
      declare
        ignored : constant State.Native_Path :=
          State.make_posix_path ("bad" & Character'Val (0) & "path");
        pragma Unreferenced (ignored);
      begin
        null;
      end;
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected,
       "POSIX NUL must be rejected before path publication.");

    rejected := False;
    begin
      declare
        invalid_units : constant Wide_String (1 .. 2) :=
          [Wide_Character'Val (16#0041#), Wide_Character'Val (0)];
        ignored : constant State.Native_Path :=
          State.make_windows_path (invalid_units);
        pragma Unreferenced (ignored);
      begin
        null;
      end;
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected,
       "Windows NUL must be rejected before path publication.");
  end test_lossless_native_path_values;

  procedure test_navigation_generation_and_stale_results
    (reporter : in out Clair.Test.Reporter.Context)
  is
    owner      : State.Context;
    first      : State.Batch;
    stale      : State.Batch;
    second     : State.Batch;
    initial    : State.Generation;
    next       : State.Generation;
    result     : State.Batch_Result;
    root       : constant State.Native_Path := State.make_posix_path ("/fixture");
    child      : constant State.Native_Path := State.make_posix_path ("/fixture/child");
  begin
    State.initialize (owner, root);
    initial := State.current_generation (owner);

    State.append
      (first,
       State.make_entry
         (child, "child", State.Directory_Entry));
    result := State.apply_batch (owner, initial, first, complete => False);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = State.Applied and then
       State.get_listing_state (owner) = State.Loading and then
       State.entry_count (owner) = 1,
       "A current partial batch must remain Loading and retain its bounded prefix.");

    next := State.begin_navigation (owner, child);
    Clair.Test.Assertions.assert_true
      (reporter,
       next /= initial and then
       State.current_generation (owner) = next and then
       State.posix_bytes_of (State.current_directory (owner)) = "/fixture/child" and then
       State.entry_count (owner) = 0,
       "Navigation must replace directory state and advance generation.");

    State.append
      (stale,
       State.make_entry
         (State.make_posix_path ("/fixture/stale"), "stale", State.File_Entry));
    result := State.apply_batch (owner, initial, stale, complete => True);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = State.Stale_Generation and then
       State.get_listing_state (owner) = State.Loading and then
       State.entry_count (owner) = 0,
       "A stale directory generation must not repopulate the new directory.");

    State.append
      (second,
       State.make_entry
         (State.make_posix_path ("/fixture/child/file"), "file", State.File_Entry));
    result := State.apply_batch (owner, next, second, complete => True);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = State.Applied and then
       State.get_listing_state (owner) = State.Ready and then
       State.entry_count (owner) = 1 and then
       State.entry_label_at (owner, 1) = "file" and then
       State.entry_kind_at (owner, 1) = State.File_Entry,
       "The current complete generation must become the authoritative listing.");

    State.finalize (owner);
  exception
    when others =>
      State.finalize (owner);
      raise;
  end test_navigation_generation_and_stale_results;

  procedure test_selection_cancel_and_repeated_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    owner    : State.Context;
    batch    : State.Batch;
    rejected : Boolean := False;
    selected : State.Native_Path;
  begin
    State.initialize (owner, State.make_posix_path ("/selection"));
    State.append
      (batch,
       State.make_entry
         (State.make_posix_path ("/selection/a"), "a", State.File_Entry));
    State.append
      (batch,
       State.make_entry
         (State.make_posix_path ("/selection/b"), "b", State.Directory_Entry));
    Clair.Test.Assertions.assert_true
      (reporter,
       State.apply_batch
         (owner, State.current_generation (owner), batch, complete => True) = State.Applied,
       "Selection fixture listing must publish.");

    State.select_entry (owner, 2);
    selected := State.selected_entry_path (owner);
    Clair.Test.Assertions.assert_true
      (reporter,
       State.selected_index (owner) = 2 and then
       State.posix_bytes_of (selected) = "/selection/b",
       "Selection must retain the exact canonical entry path.");

    begin
      State.select_entry (owner, 3);
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then State.selected_index (owner) = 2,
       "Invalid selection must fail before changing the previous selection.");

    declare
      cancelled_generation : constant State.Generation :=
        State.current_generation (owner);
    begin
      State.cancel (owner);
      Clair.Test.Assertions.assert_true
        (reporter,
         State.is_cancelled (owner) and then
         State.apply_batch
           (owner, cancelled_generation, batch, complete => True) =
             State.Stale_Generation and then
         not State.publish_failure (owner, cancelled_generation),
         "Cancellation must terminalize the owner and ignore late result publication.");
    end;

    rejected := False;
    begin
      declare
        ignored : constant State.Generation :=
          State.begin_navigation (owner, State.make_posix_path ("/after-cancel"));
        pragma Unreferenced (ignored);
      begin
        null;
      end;
    exception
      when Program_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected,
       "A cancelled owner must reject new navigation work.");

    State.finalize (owner);

    for iteration in 1 .. 256 loop
      pragma Unreferenced (iteration);
      State.initialize (owner, State.make_posix_path ("/repeat"));
      State.finalize (owner);
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       not State.is_cancelled (owner),
       "Repeated initialize/finalize must leave no retained terminal state.");
  exception
    when others =>
      State.finalize (owner);
      raise;
  end test_selection_cancel_and_repeated_lifecycle;

  procedure test_failure_and_resource_limits
    (reporter : in out Clair.Test.Reporter.Context)
  is
    owner       : State.Context;
    full_batch  : State.Batch;
    overflow    : State.Batch;
    generation  : State.Generation;
    next        : State.Generation;
    applied     : State.Batch_Result;
    rejected    : Boolean := False;
    sample_path : constant State.Native_Path := State.make_posix_path ("/huge/item");
    sample      : constant State.Item :=
      State.make_entry (sample_path, "item", State.File_Entry);
  begin
    State.initialize (owner, State.make_posix_path ("/failure"));
    generation := State.current_generation (owner);
    Clair.Test.Assertions.assert_true
      (reporter,
       State.publish_failure (owner, generation) and then
       State.get_listing_state (owner) = State.Failed and then
       State.entry_count (owner) = 0,
       "A current enumeration failure must become explicit empty failure state.");

    next := State.begin_navigation (owner, State.make_posix_path ("/huge"));
    Clair.Test.Assertions.assert_true
      (reporter,
       not State.publish_failure (owner, generation) and then
       State.current_generation (owner) = next and then
       State.get_listing_state (owner) = State.Loading,
       "A stale failure must not replace a newer loading generation.");

    for index in 1 .. State.MAX_BATCH_ENTRIES loop
      pragma Unreferenced (index);
      State.append (full_batch, sample);
    end loop;

    begin
      State.append (full_batch, sample);
    exception
      when Constraint_Error =>
        rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then State.length (full_batch) = State.MAX_BATCH_ENTRIES,
       "One handoff batch must enforce its finite entry bound before mutation.");

    for batch_index in 1 .. State.MAX_RETAINED_ENTRIES / State.MAX_BATCH_ENTRIES loop
      pragma Unreferenced (batch_index);
      applied := State.apply_batch (owner, next, full_batch, complete => False);
      exit when applied /= State.Applied;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       applied = State.Applied and then
       State.entry_count (owner) = State.MAX_RETAINED_ENTRIES and then
       State.get_listing_state (owner) = State.Loading,
       "The retained listing may reach but must not exceed its finite entry bound.");

    State.append (overflow, sample);
    applied := State.apply_batch (owner, next, overflow, complete => True);
    Clair.Test.Assertions.assert_true
      (reporter,
       applied = State.Resource_Limit_Reached and then
       State.get_listing_state (owner) = State.Resource_Limited and then
       State.entry_count (owner) = 0 and then
       State.selected_index (owner) = 0,
       "Oversized directories must fail closed without exposing a selectable prefix.");

    declare
      big_label : constant String (1 .. 220_000) := [others => 'x'];
      big_item  : constant State.Item :=
        State.make_entry
          (State.make_posix_path ("/bytes/item"), big_label, State.File_Entry);
      big_batch : State.Batch;
      byte_generation : State.Generation;
      byte_rejected   : Boolean := False;
    begin
      byte_generation :=
        State.begin_navigation (owner, State.make_posix_path ("/bytes"));
      State.append (big_batch, big_item);
      State.append (big_batch, big_item);
      begin
        State.append (big_batch, big_item);
      exception
        when Constraint_Error =>
          byte_rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter,
         byte_rejected and then
         State.length (big_batch) = 2 and then
         State.retained_bytes (big_batch) <= State.MAX_BATCH_BYTES,
         "One handoff batch must enforce its finite retained-byte bound.");

      for batch_index in 1 .. 4 loop
        pragma Unreferenced (batch_index);
        applied :=
          State.apply_batch
            (owner, byte_generation, big_batch, complete => False);
        exit when applied /= State.Applied;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter,
         applied = State.Applied and then
         State.get_listing_state (owner) = State.Loading,
         "A byte-bounded listing may approach the retained byte budget.");

      applied :=
        State.apply_batch
          (owner, byte_generation, big_batch, complete => True);
      Clair.Test.Assertions.assert_true
        (reporter,
         applied = State.Resource_Limit_Reached and then
         State.get_listing_state (owner) = State.Resource_Limited and then
         State.entry_count (owner) = 0,
         "The retained byte budget must fail closed before unbounded growth.");
    end;

    State.finalize (owner);
  exception
    when others =>
      State.finalize (owner);
      raise;
  end test_failure_and_resource_limits;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File dialog lossless native path values",
       test_lossless_native_path_values'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File dialog navigation generation and stale results",
       test_navigation_generation_and_stale_results'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File dialog selection cancel and repeated lifecycle",
       test_selection_cancel_and_repeated_lifecycle'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File dialog failure and resource limits",
       test_failure_and_resource_limits'access);
  end run;

end Tests.File_Dialog_State;

-- ============================================================================
-- tests-text_document_native.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Directories;
with Ada.Streams;
with Ada.Streams.Stream_IO;
with Ada.Strings.Unbounded;
with Clair.Test.Assertions;
with Guiyom.Text_Document;

package body Tests.Text_Document_Native is

  package Document renames Guiyom.Text_Document;
  package SIO renames Ada.Streams.Stream_IO;
  package UString renames Ada.Strings.Unbounded;

  use type Ada.Directories.File_Size;
  use type Ada.Streams.Stream_Element_Offset;
  use type Document.Offset;
  use type Document.Status;

  MARKER_OFFSET : constant Document.Offset := Document.Offset (2 ** 42);
  PATH : constant String := "build/tmp/te-b2-native-source.bin";
  SAVE_SOURCE_PATH : constant String := "build/tmp/te-b4-save-source.bin";
  SAVE_OUTPUT_PATH : constant String := "build/tmp/te-b4-save-output.bin";
  SAVE_EXISTING_PATH : constant String := "build/tmp/te-b4-save-existing.bin";
  SAVE_STALE_PATH : constant String := "build/tmp/te-b4-save-stale.bin";
  SAVE_FAILED_PATH : constant String := "build/tmp/te-b4-save-failed.bin";
  SAVE_EMPTY_SOURCE_PATH : constant String :=
    "build/tmp/te-b4-save-empty-source.bin";
  SAVE_EMPTY_OUTPUT_PATH : constant String :=
    "build/tmp/te-b4-save-empty-output.bin";

  procedure write_text (path : String; text : String)
  is
    file : SIO.File_Type;
    data : Ada.Streams.Stream_Element_Array
      (1 .. Ada.Streams.Stream_Element_Offset (text'Length));
  begin
    for index in text'Range loop
      data (Ada.Streams.Stream_Element_Offset (index - text'First + 1)) :=
        Ada.Streams.Stream_Element (Character'Pos (text (index)));
    end loop;
    SIO.Create (file, SIO.Out_File, path);
    if data'Length /= 0 then
      SIO.Write (file, data);
    end if;
    SIO.Close (file);
  exception
    when others =>
      if SIO.Is_Open (file) then
        SIO.Close (file);
      end if;
      raise;
  end write_text;

  function read_text (path : String) return String
  is
    file : SIO.File_Type;
    size : constant Natural := Natural (Ada.Directories.Size (path));
    data : Ada.Streams.Stream_Element_Array
      (1 .. Ada.Streams.Stream_Element_Offset (size));
    last : Ada.Streams.Stream_Element_Offset;
    text : String (1 .. size);
  begin
    SIO.Open (file, SIO.In_File, path);
    if size /= 0 then
      SIO.Read (file, data, last);
      if last /= data'Last then
        raise Program_Error with "Text_Document native fixture short read";
      end if;
      for index in text'Range loop
        text (index) := Character'Val
          (data (Ada.Streams.Stream_Element_Offset (index)));
      end loop;
    end if;
    SIO.Close (file);
    return text;
  exception
    when others =>
      if SIO.Is_Open (file) then
        SIO.Close (file);
      end if;
      raise;
  end read_text;

  procedure remove_if_exists (path : String) is
  begin
    if Ada.Directories.Exists (path) then
      Ada.Directories.Delete_File (path);
    end if;
  exception
    when others =>
      null;
  end remove_if_exists;

  procedure remove_fixture is
  begin
    remove_if_exists (PATH);
    remove_if_exists (SAVE_SOURCE_PATH);
    remove_if_exists (SAVE_OUTPUT_PATH);
    remove_if_exists (SAVE_EXISTING_PATH);
    remove_if_exists (SAVE_STALE_PATH);
    remove_if_exists (SAVE_FAILED_PATH);
    remove_if_exists (SAVE_EMPTY_SOURCE_PATH);
    remove_if_exists (SAVE_EMPTY_OUTPUT_PATH);
  end remove_fixture;

  procedure make_sparse_fixture is
    file   : SIO.File_Type;
    header : constant Ada.Streams.Stream_Element_Array (1 .. 4) :=
      [Character'Pos ('H'), Character'Pos ('E'),
       Character'Pos ('A'), Character'Pos ('D')];
    marker : constant Ada.Streams.Stream_Element_Array (1 .. 1) := [16#5A#];
  begin
    remove_fixture;
    if not Ada.Directories.Exists ("build/tmp") then
      Ada.Directories.Create_Path ("build/tmp");
    end if;
    SIO.Create (file, SIO.Out_File, PATH);
    SIO.Write (file, header);
    SIO.Set_Index (file, SIO.Count (MARKER_OFFSET + 1));
    SIO.Write (file, marker);
    SIO.Close (file);
  exception
    when others =>
      if SIO.Is_Open (file) then
        SIO.Close (file);
      end if;
      remove_fixture;
      raise;
  end make_sparse_fixture;

  procedure test_native_positional_read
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
    make_sparse_fixture;
    Document.open_posix
      (context, Ada.Directories.Full_Name (PATH), result);
    Document.acquire_hold (context, hold, result);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then
       Document.extent (hold) = MARKER_OFFSET + 1 and then
       Document.current_revision (hold) = Document.INITIAL_REVISION,
       "Native source open must preserve the exact source extent.");

    Document.read
      (hold, 0, 4, data, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then complete and then next = 4 and then
       UString.To_String (data) = "HEAD",
       "Native positional read must recover bytes at the start of the source.");

    Document.read
      (hold, MARKER_OFFSET, 1, data, next, revision, complete, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then complete and then
       next = MARKER_OFFSET + 1 and then UString.To_String (data) = "Z",
       "Native positional read must recover a byte after a sparse 4 TiB source hole.");

    Document.close (context);
    Document.release (hold);
    remove_fixture;
  exception
    when others =>
      Document.close (context);
      Document.release (hold);
      remove_fixture;
      raise;
  end test_native_positional_read;

  procedure test_distinct_destination_materialization
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    hold    : Document.Hold;
    result  : Document.Status;
    cleanup : Document.Status;
    rev     : Document.Revision;
  begin
    remove_fixture;
    if not Ada.Directories.Exists ("build/tmp") then
      Ada.Directories.Create_Path ("build/tmp");
    end if;
    write_text (SAVE_SOURCE_PATH, "abcdef");
    Document.open_posix
      (context, Ada.Directories.Full_Name (SAVE_SOURCE_PATH), result);
    Document.acquire_hold (context, hold, result);
    Document.replace_range
      (context, Document.INITIAL_REVISION, 2, 4, "XY", result);
    rev := Document.current_revision (hold);
    Document.materialize_posix
      (hold, rev, Ada.Directories.Full_Name (SAVE_OUTPUT_PATH), result, cleanup);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then cleanup = Document.Success and then
       not Document.is_dirty (hold) and then
       read_text (SAVE_OUTPUT_PATH) = "abXYef" and then
       read_text (SAVE_SOURCE_PATH) = "abcdef",
       "Successful materialization must write a distinct complete snapshot and " &
       "clear dirty state without modifying the source.");

    Document.replace_range (context, rev, 0, 0, "Q", result);
    rev := Document.current_revision (hold);
    write_text (SAVE_EXISTING_PATH, "KEEP");
    Document.materialize_posix
      (hold, rev, Ada.Directories.Full_Name (SAVE_EXISTING_PATH), result, cleanup);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Already_Exists and then cleanup = Document.Success and then
       Document.is_dirty (hold) and then
       read_text (SAVE_EXISTING_PATH) = "KEEP",
       "Persistence must refuse an existing destination and preserve dirty state.");

    Document.materialize_posix
      (hold, rev - 1, Ada.Directories.Full_Name (SAVE_STALE_PATH), result, cleanup);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Stale_Revision and then cleanup = Document.Success and then
       Document.is_dirty (hold) and then
       not Ada.Directories.Exists (SAVE_STALE_PATH),
       "Stale persistence must fail before destination creation.");

    Document.close (context);
    Document.release (hold);
    remove_fixture;
  exception
    when others =>
      Document.close (context);
      Document.release (hold);
      remove_fixture;
      raise;
  end test_distinct_destination_materialization;

  procedure test_empty_document_materialization
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    hold    : Document.Hold;
    result  : Document.Status;
    cleanup : Document.Status;
  begin
    remove_fixture;
    if not Ada.Directories.Exists ("build/tmp") then
      Ada.Directories.Create_Path ("build/tmp");
    end if;
    write_text (SAVE_EMPTY_SOURCE_PATH, "");
    Document.open_posix
      (context, Ada.Directories.Full_Name (SAVE_EMPTY_SOURCE_PATH), result);
    Document.acquire_hold (context, hold, result);
    Document.materialize_posix
      (hold,
       Document.INITIAL_REVISION,
       Ada.Directories.Full_Name (SAVE_EMPTY_OUTPUT_PATH),
       result,
       cleanup);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Success and then cleanup = Document.Success and then
       Ada.Directories.Exists (SAVE_EMPTY_OUTPUT_PATH) and then
       Ada.Directories.Size (SAVE_EMPTY_OUTPUT_PATH) = 0 and then
       not Document.is_dirty (hold),
       "Empty-document materialization must create one empty destination and " &
       "complete without a data buffer.");

    Document.close (context);
    Document.release (hold);
    remove_fixture;
  exception
    when others =>
      Document.close (context);
      Document.release (hold);
      remove_fixture;
      raise;
  end test_empty_document_materialization;

  procedure test_materialization_failure_aborts_output
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    hold    : Document.Hold;
    result  : Document.Status;
    cleanup : Document.Status;
    rev     : Document.Revision;
  begin
    remove_fixture;
    if not Ada.Directories.Exists ("build/tmp") then
      Ada.Directories.Create_Path ("build/tmp");
    end if;
    write_text (SAVE_SOURCE_PATH, "abcdefgh");
    Document.open_posix
      (context, Ada.Directories.Full_Name (SAVE_SOURCE_PATH), result);
    Document.acquire_hold (context, hold, result);
    Document.replace_range
      (context, Document.INITIAL_REVISION, 0, 0, "Z", result);
    rev := Document.current_revision (hold);

    -- Truncate the still-open immutable source after the edit was accepted. The
    -- stored source extent remains the original value, so materialization must
    -- encounter an explicit short-read failure rather than fabricate success.
    write_text (SAVE_SOURCE_PATH, "");
    Document.materialize_posix
      (hold, rev, Ada.Directories.Full_Name (SAVE_FAILED_PATH), result, cleanup);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Document.Io_Failure and then cleanup = Document.Success and then
       Document.is_dirty (hold) and then
       Document.current_revision (hold) = rev and then
       not Ada.Directories.Exists (SAVE_FAILED_PATH),
       "Failed materialization must remove partial output and preserve document " &
       "revision/dirty state.");

    Document.close (context);
    Document.release (hold);
    remove_fixture;
  exception
    when others =>
      Document.close (context);
      Document.release (hold);
      remove_fixture;
      raise;
  end test_materialization_failure_aborts_output;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document native sparse 4 TiB positional read",
       test_native_positional_read'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document distinct-destination materialization",
       test_distinct_destination_materialization'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document empty materialization",
       test_empty_document_materialization'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text document failed materialization abort",
       test_materialization_failure_aborts_output'access);
  end run;

end Tests.Text_Document_Native;

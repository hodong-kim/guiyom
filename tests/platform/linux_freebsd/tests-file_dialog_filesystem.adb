-- ============================================================================
-- tests-file_dialog_filesystem.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Directories;
with Ada.Strings;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Clair.Test.Assertions;
with Guiyom.File_Dialog_Filesystem;
with Guiyom.File_Dialog_State;
with Interfaces.C;

package body Tests.File_Dialog_Filesystem is

  package FS renames Guiyom.File_Dialog_Filesystem;
  package State renames Guiyom.File_Dialog_State;

  use type FS.Status;
  use type State.Batch_Result;
  use type State.Entry_Kind;
  use type State.Listing_State;

  function getpid return Interfaces.C.int
  with Import, Convention => C, External_Name => "getpid";

  function image (value : Natural) return String is
  begin
    return Ada.Strings.Fixed.Trim
      (Natural'Image (value), Ada.Strings.Both);
  end image;

  function wide_ascii (value : String) return Wide_String is
    result : Wide_String (1 .. value'Length);
  begin
    for index in value'Range loop
      result (index - value'First + 1) :=
        Wide_Character'Val (Character'Pos (value (index)));
    end loop;
    return result;
  end wide_ascii;

  procedure create_file (path : String) is
    file : Ada.Text_IO.File_Type;
  begin
    Ada.Text_IO.Create (file, Ada.Text_IO.Out_File, path);
    Ada.Text_IO.Put (file, "x");
    Ada.Text_IO.Close (file);
  exception
    when others =>
      if Ada.Text_IO.Is_Open (file) then
        Ada.Text_IO.Close (file);
      end if;
      raise;
  end create_file;

  procedure test_real_posix_enumeration
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : constant String :=
      "build/tmp/guiyom-file-dialog-filesystem-" &
      image (Natural (getpid));
    raw_name : constant String :=
      "raw-" & Character'Val (16#FF#);
    empty_root : constant String := root & "-empty";
    expected_entries : constant Natural := 133;
    absolute_root : Ada.Strings.Unbounded.Unbounded_String;
    absolute_empty_root : Ada.Strings.Unbounded.Unbounded_String;
    cursor    : FS.Cursor;
    owner     : State.Context;
    batch     : State.Batch;
    status    : FS.Status;
    applied   : State.Batch_Result;
    complete  : Boolean := False;
    batches   : Natural := 0;
    raw_seen  : Boolean := False;
    file_seen : Boolean := False;
    dir_seen  : Boolean := False;
    owner_initialized : Boolean := False;

    procedure cleanup is
    begin
      FS.close (cursor);
      if owner_initialized then
        State.finalize (owner);
        owner_initialized := False;
      end if;
      if Ada.Directories.Exists (root) then
        Ada.Directories.Delete_Tree (root);
      end if;
      if Ada.Directories.Exists (empty_root) then
        Ada.Directories.Delete_Tree (empty_root);
      end if;
    end cleanup;
  begin
    Ada.Directories.Create_Path ("build/tmp");
    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
    if Ada.Directories.Exists (empty_root) then
      Ada.Directories.Delete_Tree (empty_root);
    end if;
    Ada.Directories.Create_Directory (root);
    Ada.Directories.Create_Directory (empty_root);
    Ada.Directories.Create_Directory (root & "/child");
    create_file (root & "/alpha.txt");
    create_file (root & "/" & raw_name);
    for index in 1 .. 130 loop
      create_file (root & "/item-" & image (index));
    end loop;
    absolute_root := Ada.Strings.Unbounded.To_Unbounded_String
      (Ada.Directories.Full_Name (root));
    absolute_empty_root := Ada.Strings.Unbounded.To_Unbounded_String
      (Ada.Directories.Full_Name (empty_root));

    State.initialize
      (owner,
       State.make_posix_path (Ada.Strings.Unbounded.To_String (absolute_root)));
    owner_initialized := True;
    FS.open
      (cursor,
       State.make_posix_path (Ada.Strings.Unbounded.To_String (absolute_root)),
       status);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = FS.Success and then FS.is_open (cursor),
       "Real POSIX directory enumeration must open an explicit directory path.");

    loop
      FS.read_batch (cursor, batch, complete, status);
      batches := batches + 1;
      Clair.Test.Assertions.assert_true
        (reporter,
         status = FS.Success and then
         State.length (batch) <= State.MAX_BATCH_ENTRIES and then
         State.retained_bytes (batch) <= State.MAX_BATCH_BYTES,
         "Each native directory handoff must stay within the FDLG-01 batch budget.");

      applied := State.apply_batch
        (owner,
         State.current_generation (owner),
         batch,
         complete);
      Clair.Test.Assertions.assert_true
        (reporter,
         applied = State.Applied,
         "A current native directory batch must publish into the navigation owner.");
      exit when complete;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       batches >= 2 and then
       not FS.is_open (cursor) and then
       State.get_listing_state (owner) = State.Ready and then
       State.entry_count (owner) = expected_entries,
       "A directory larger than one batch must complete without unbounded handoff work.");

    for index in 1 .. State.entry_count (owner) loop
      declare
        label : constant String := State.entry_label_at (owner, index);
        path  : constant State.Native_Path := State.entry_path_at (owner, index);
        kind  : constant State.Entry_Kind := State.entry_kind_at (owner, index);
      begin
        if label = "alpha.txt" then
          file_seen :=
            kind = State.File_Entry and then
            State.posix_bytes_of (path) =
              Ada.Strings.Unbounded.To_String (absolute_root) & "/alpha.txt";
        elsif label = "child" then
          dir_seen :=
            kind = State.Directory_Entry and then
            State.posix_bytes_of (path) =
              Ada.Strings.Unbounded.To_String (absolute_root) & "/child";
        elsif label = "raw-\xFF" then
          raw_seen :=
            kind = State.File_Entry and then
            State.posix_bytes_of (path) =
              Ada.Strings.Unbounded.To_String (absolute_root) & "/" & raw_name;
        end if;
      end;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       file_seen and then dir_seen and then raw_seen,
       "Enumeration must preserve exact POSIX identity while escaping an invalid UTF-8 label.");

    declare
      kind      : State.Entry_Kind;
      parent    : State.Native_Path;
      available : Boolean;
      base      : constant String := Ada.Strings.Unbounded.To_String (absolute_root);
      raw_path  : constant State.Native_Path :=
        State.make_posix_path (base & "/" & raw_name);
    begin
      FS.query_kind (State.make_posix_path (base & "/alpha.txt"), kind, status);
      Clair.Test.Assertions.assert_true
        (reporter,
         status = FS.Success and then kind = State.File_Entry,
         "Native revalidation must identify an existing regular file.");

      FS.query_kind (State.make_posix_path (base & "/child"), kind, status);
      Clair.Test.Assertions.assert_true
        (reporter,
         status = FS.Success and then kind = State.Directory_Entry,
         "Native revalidation must identify an existing directory.");

      FS.query_kind (State.make_posix_path (base & "/missing"), kind, status);
      Clair.Test.Assertions.assert_true
        (reporter,
         status = FS.Not_Found and then kind = State.Other_Entry,
         "Native revalidation must report a vanished path without stale type authority.");

      FS.query_kind (State.make_posix_path ("relative/path"), kind, status);
      Clair.Test.Assertions.assert_true
        (reporter,
         status = FS.Invalid_Path and then kind = State.Other_Entry,
         "Native revalidation must not acquire process-CWD authority.");

      FS.parent_path
        (State.make_posix_path (base & "/child"),
         available, parent, status);
      Clair.Test.Assertions.assert_true
        (reporter,
         status = FS.Success and then available and then
         State.posix_bytes_of (parent) = base,
         "Native parent traversal must preserve the exact containing directory identity.");

      FS.parent_path (State.make_posix_path ("/"), available, parent, status);
      Clair.Test.Assertions.assert_true
        (reporter,
         status = FS.Success and then not available,
         "POSIX root must terminate parent traversal without inventing a parent.");

      FS.parent_path
        (State.make_posix_path ("relative/path"), available, parent, status);
      Clair.Test.Assertions.assert_true
        (reporter,
         status = FS.Invalid_Path and then not available,
         "Parent traversal must reject relative paths without consulting process CWD.");

      Clair.Test.Assertions.assert_true
        (reporter,
         FS.display_text (raw_path) = base & "/raw-\xFF",
         "Path presentation may escape invalid UTF-8 while canonical bytes remain unchanged.");
    end;

    FS.close (cursor);
    FS.close (cursor);

    FS.open
      (cursor,
       State.make_posix_path
         (Ada.Strings.Unbounded.To_String (absolute_empty_root)),
       status);
    State.clear (batch);
    if status = FS.Success then
      FS.read_batch (cursor, batch, complete, status);
    end if;
    Clair.Test.Assertions.assert_true
      (reporter,
       status = FS.Success and then complete and then
       State.length (batch) = 0 and then not FS.is_open (cursor),
       "An empty native directory must complete with one empty bounded batch.");
    FS.close (cursor);

    FS.open
      (cursor,
       State.make_posix_path
         (Ada.Strings.Unbounded.To_String (absolute_root) & "/missing"),
       status);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = FS.Not_Found and then not FS.is_open (cursor),
       "Missing directory open must report Not_Found without publishing a handle.");

    FS.open
      (cursor,
       State.make_posix_path
         (Ada.Strings.Unbounded.To_String (absolute_root) & "/alpha.txt"),
       status);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = FS.Not_Directory and then not FS.is_open (cursor),
       "A file path must fail directory open as Not_Directory.");

    FS.open
      (cursor, State.make_posix_path ("relative/path"), status);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = FS.Invalid_Path and then not FS.is_open (cursor),
       "Native enumeration must reject relative paths instead of depending on process CWD.");

    FS.open
      (cursor,
       State.make_windows_path
         ([Wide_Character'Val (16#0043#),
           Wide_Character'Val (16#003A#),
           Wide_Character'Val (16#005C#)]),
       status);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = FS.Invalid_Path_Kind and then not FS.is_open (cursor),
       "The POSIX backend must reject Windows path identity without reinterpretation.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_real_posix_enumeration;

  procedure test_portable_parent_and_presentation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    status    : FS.Status;
    available : Boolean;
    parent    : State.Native_Path;

    procedure assert_windows_parent
      (source            : String;
       expected          : String;
       expect_available  : Boolean;
       message           : String)
    is
      path : constant State.Native_Path :=
        State.make_windows_path (wide_ascii (source));
    begin
      FS.parent_path (path, available, parent, status);
      Clair.Test.Assertions.assert_true
        (reporter,
         status = FS.Success and then
         available = expect_available and then
         (not expect_available or else
          State.windows_units_of (parent) = wide_ascii (expected)),
         message);
    end assert_windows_parent;
  begin
    assert_windows_parent
      ("C:\", "C:\", False,
       "Windows drive root must terminate lexical parent traversal.");
    assert_windows_parent
      ("C:\dir\leaf", "C:\dir", True,
       "Windows drive parent traversal must preserve UTF-16 path identity.");
    assert_windows_parent
      ("\\server\share\", "\\server\share\", False,
       "Windows UNC share root must terminate parent traversal.");
    assert_windows_parent
      ("\\server\share\child", "\\server\share\", True,
       "Windows UNC parent traversal must stop at the share root.");
    assert_windows_parent
      ("\\?\C:\dir", "\\?\C:\", True,
       "Windows extended drive parent traversal must preserve its root prefix.");
    assert_windows_parent
      ("\\?\UNC\server\share\child",
       "\\?\UNC\server\share\",
       True,
       "Windows extended UNC traversal must stop at the share root.");

    FS.parent_path
      (State.make_windows_path (wide_ascii ("C:relative")),
       available, parent, status);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = FS.Invalid_Path and then not available,
       "Windows drive-relative paths must not acquire ambient process-CWD authority.");

    declare
      kind : State.Entry_Kind;
    begin
      FS.query_kind
        (State.make_windows_path (wide_ascii ("C:relative")), kind, status);
      Clair.Test.Assertions.assert_true
        (reporter,
         status = FS.Invalid_Path and then kind = State.Other_Entry,
         "Windows native revalidation must reject drive-relative paths before OS access.");
    end;

    declare
      units : constant Wide_String :=
        [Wide_Character'Val (16#0043#),
         Wide_Character'Val (16#003A#),
         Wide_Character'Val (16#005C#),
         Wide_Character'Val (16#D800#)];
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         FS.display_text (State.make_windows_path (units)) = "C:\\uD800",
         "Windows presentation must escape an unpaired UTF-16 surrogate only in text.");
    end;
  end test_portable_parent_and_presentation;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File dialog real POSIX bounded enumeration",
       test_real_posix_enumeration'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File dialog portable parent and presentation",
       test_portable_parent_and_presentation'access);
  end run;

end Tests.File_Dialog_Filesystem;

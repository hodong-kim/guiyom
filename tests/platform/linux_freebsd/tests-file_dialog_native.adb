-- ============================================================================
-- tests-file_dialog_native.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Event_Loop_Test_Support;
with Ada.Directories;
with Ada.Exceptions;
with Ada.Environment_Variables;
with Ada.Strings;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Ada.Unchecked_Deallocation;
with Clair.Event_Loop;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Events;
with Guiyom.Display.XCB;
with Guiyom.Display.XCB.Tester;
with Guiyom.File_Dialog_State;
with Guiyom.Session;
with Guiyom.Session.Event_Source;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Session_Internals;
with Guiyom.Session.Tester;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session.XCB_Runtime_Fixture;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.File_Dialog;
with Guiyom.Widget.File_Dialog.Tester;
with Guiyom.Widget.List_View;
with Guiyom.Widget.Text_Field;
with Guiyom.Widget.Window;
with Interfaces.C;
with System;
with System.Address_To_Access_Conversions;

package body Tests.File_Dialog_Native is

  package State renames Guiyom.File_Dialog_State;
  package Dialog renames Guiyom.Widget.File_Dialog;
  package Dialog_Tester renames Guiyom.Widget.File_Dialog.Tester;
  package UString renames Ada.Strings.Unbounded;

  use type Clair.Status.Code;
  use type Dialog.Completion_Kind;
  use type Guiyom.Session_Internals.Blocking_Work_Item_Access;
  use type Guiyom.Widget.Button.Button_Access;
  use type Guiyom.Widget.List_View.List_View_Access;
  use type Guiyom.Widget.Text_Field.Text_Field_Access;
  use type Guiyom.Widget.Widget_Access;
  use type Interfaces.C.int;
  use type Interfaces.C.unsigned;
  use type State.Entry_Kind;
  use type State.Listing_State;

  function getpid return Interfaces.C.int
  with Import, Convention => C, External_Name => "getpid";

  function geteuid return Interfaces.C.unsigned
  with Import, Convention => C, External_Name => "geteuid";

  function chmod
    (path : System.Address;
     mode : Interfaces.C.unsigned) return Interfaces.C.int
  with Import, Convention => C, External_Name => "chmod";

  procedure set_mode
    (path : String;
     mode : Interfaces.C.unsigned)
  is
    c_path : aliased String := path & Character'Val (0);
  begin
    if chmod (c_path (c_path'First)'Address, mode) /= 0 then
      raise Program_Error with
        "File Dialog native test could not change fixture permissions";
    end if;
  end set_mode;

  function image (value : Natural) return String is
  begin
    return Ada.Strings.Fixed.Trim
      (Natural'Image (value), Ada.Strings.Both);
  end image;

  -- The current Session handoff owns two workers. Occupying both makes the
  -- File Dialog work item remain in the bounded pending queue, so navigation
  -- and teardown can be tested before the filesystem callback begins.
  TEST_BLOCKING_WORKERS : constant Positive := 2;

  protected type Blocking_Gate is
    procedure note_entered;
    entry wait_for_release;
    procedure release_all;
    function entered_count return Natural;
  private
    released : Boolean := False;
    entered  : Natural := 0;
  end Blocking_Gate;

  protected body Blocking_Gate is
    procedure note_entered is
    begin
      entered := entered + 1;
    end note_entered;

    entry wait_for_release when released is
    begin
      null;
    end wait_for_release;

    procedure release_all is
    begin
      released := True;
    end release_all;

    function entered_count return Natural is
    begin
      return entered;
    end entered_count;
  end Blocking_Gate;

  type Blocking_Gate_Access is access all Blocking_Gate;

  type Blocking_Test_Work is
    new Guiyom.Session_Internals.Blocking_Work_Item with record
      gate : Blocking_Gate_Access := null;
    end record;

  overriding procedure run_blocking (self : in out Blocking_Test_Work) is
  begin
    if self.gate = null then
      raise Program_Error with
        "File Dialog native test blocker has no gate";
    end if;
    self.gate.note_entered;
    self.gate.wait_for_release;
  end run_blocking;

  procedure Free_Blocking_Item is new Ada.Unchecked_Deallocation
    (Object => Guiyom.Session_Internals.Blocking_Work_Item'Class,
     Name   => Guiyom.Session_Internals.Blocking_Work_Item_Access);

  type Completion_Count is new Interfaces.Unsigned_32 with Atomic;

  type Completion_Probe is record
    count : Completion_Count := 0;
    kind  : Dialog.Completion_Kind := Dialog.Cancelled;
    path  : Dialog.Native_Path;
    check_reentry : Boolean := False;
    dialog_copy : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    parent_copy : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    stale_dialog_rejected : Boolean := False;
    parent_reentry_succeeded : Boolean := False;
  end record;

  package Probe_Conversions is new System.Address_To_Access_Conversions
    (Completion_Probe);
  use type Probe_Conversions.Object_Pointer;

  procedure on_completion
    (result    : Dialog.Completion;
     user_data : System.Address)
  is
    probe : constant Probe_Conversions.Object_Pointer :=
      Probe_Conversions.To_Pointer (user_data);
  begin
    if probe = null then
      raise Program_Error with
        "File Dialog native test completion probe is null";
    end if;
    probe.kind := result.kind;
    if result.kind = Dialog.Accepted then
      probe.path := result.path;
    end if;

    if probe.check_reentry then
      declare
        stale : Guiyom.Widget.Window.Handle := probe.dialog_copy;
      begin
        begin
          declare
            ignored : constant Guiyom.Window_Handle := stale.get_handle;
            pragma Unreferenced (ignored);
          begin
            null;
          end;
        exception
          when Program_Error =>
            probe.stale_dialog_rejected := True;
        end;
      end;

      declare
        parent : Guiyom.Widget.Window.Handle := probe.parent_copy;
        ignored : constant Guiyom.Window_Handle := parent.get_handle;
        pragma Unreferenced (ignored);
      begin
        probe.parent_reentry_succeeded := True;
      end;
    end if;

    -- Publish completion last. Native acceptance can complete on the Session
    -- blocking worker, so the atomic count is the test's visibility barrier.
    probe.count := probe.count + 1;
  end on_completion;

  type Test_Fixture is limited record
    session             : aliased Guiyom.Session.Context;
    parent              : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    dialog              : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    session_initialized : Boolean := False;
    dialog_live         : Boolean := False;
  end record;

  procedure finalize (fixture : in out Test_Fixture);

  procedure initialize (fixture : in out Test_Fixture) is
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (fixture.session);
    fixture.session_initialized := True;
    fixture.parent := Guiyom.Widget.Window.create
                        (context             => fixture.session'Unchecked_Access,
                         initial_client_size =>
                           (width  => Guiyom.Extent(800),
                            height => Guiyom.Extent(600)),
                         title               => "Native File Dialog parent");
  exception
    when others =>
      finalize (fixture);
      raise;
  end initialize;

  procedure pump_session (fixture : in out Test_Fixture) is
  begin
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test
      (fixture.session);
  end pump_session;

  procedure wait_for_retirement_through_event_source
    (session   : in out Guiyom.Session.Context;
     main_loop : in out Clair.Event_Loop.Context;
     expected_window_count : Natural)
  is
    status     : Clair.Status.Code;
    dispatched : Boolean := False;
    idle       : Boolean := False;
  begin
    -- Terminal completion is published from the blocking worker before that
    -- worker returns. Wait for worker ownership without directly dispatching
    -- the Session so post-completion retirement must cross the production
    -- Session.Event_Source callback.
    for attempt in 1 .. 5_000 loop
      pragma Unreferenced (attempt);
      idle := Guiyom.Session.Tester.blocking_work_is_idle_for_test (session);
      exit when idle;
      delay 0.001;
    end loop;
    if not idle then
      raise Program_Error with
        "File Dialog worker did not quiesce before Event Source dispatch";
    end if;

    for attempt in 1 .. 5_000 loop
      pragma Unreferenced (attempt);
      status := Clair.Event_Loop.iterate (main_loop, 1_000, dispatched);
      if status /= Clair.Status.OK then
        raise Program_Error with
          "File Dialog Session Event Source callback failed";
      end if;
      if not dispatched then
        raise Program_Error with
          "File Dialog retirement lost its Session Event Source wakeup";
      end if;

      exit when
        Guiyom.Session.Tester.z_order_window_count (session) =
          expected_window_count and then
        Guiyom.Session.Tester.z_order_is_valid (session) and then
        Guiyom.Session.Tester.pending_terminal_destroy_count (session) = 0 and then
        Guiyom.Session.Tester.pending_widget_gc_count (session) = 0;
    end loop;

    if Guiyom.Session.Tester.z_order_window_count (session) /=
         expected_window_count or else
       not Guiyom.Session.Tester.z_order_is_valid (session) or else
       Guiyom.Session.Tester.pending_terminal_destroy_count (session) /= 0 or else
       Guiyom.Session.Tester.pending_widget_gc_count (session) /= 0
    then
      raise Program_Error with
        "File Dialog Event Source retirement did not quiesce";
    end if;
  end wait_for_retirement_through_event_source;

  procedure finalize (fixture : in out Test_Fixture) is
    idle : Boolean := False;
  begin
    if fixture.dialog_live and then not fixture.dialog.is_null then
      Guiyom.Widget.Window.destroy (fixture.dialog);
      fixture.dialog_live := False;
    end if;
    fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;

    if fixture.session_initialized then
      -- Window retirement may be parked behind a queued filesystem
      -- callback. All File Dialog native scenarios must retain their
      -- fixture storage and Session until the exact blocking-worker pool
      -- has completed its callbacks and handoff receipts in every case.
      for attempt in 1 .. 5_000 loop
        idle := Guiyom.Session.Tester.blocking_work_is_idle_for_test
          (fixture.session);
        if idle then
          -- Worker-Pool idle omits completed handoff markers. Drain them
          -- through Session's existing owner and require all logical work
          -- and completion receipts to settle before fixture reclamation.
          idle := Guiyom.Session.Tester.blocking_work_outstanding_for_test
            (fixture.session) = 0 and then
            Guiyom.Session.Tester.blocking_completed_count_for_test
              (fixture.session) = 0;
        end if;
        exit when idle;
        pump_session (fixture);
        delay 0.001;
      end loop;
      if not idle then
        raise Program_Error with
          "File Dialog native fixture workers did not quiesce";
      end if;
      pump_session (fixture);
    end if;

    if not fixture.parent.is_null then
      Guiyom.Widget.Window.destroy (fixture.parent);
    end if;

    if fixture.session_initialized then
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test
        (fixture.session);
      Guiyom.Session.Tester.process_widget_gc_for_test (fixture.session);
      Guiyom.Session.Reference_Runtime_Fixture.finalize (fixture.session);
      fixture.session_initialized := False;
    end if;
  end finalize;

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

  procedure occupy_blocking_workers
    (fixture : in out Test_Fixture;
     gate    : aliased in out Blocking_Gate)
  is
    item     : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
    accepted : Boolean;
    status   : Clair.Status.Code;
  begin
    for index in 1 .. TEST_BLOCKING_WORKERS loop
      pragma Unreferenced (index);
      item := new Blocking_Test_Work'(gate => gate'Unchecked_Access);
      status := Guiyom.Session.Widget_Bridge.submit_blocking_work
        (fixture.session, item, accepted);
      if status /= Clair.Status.OK or else not accepted then
        if item /= null then
          Free_Blocking_Item (item);
        end if;
        raise Program_Error with
          "File Dialog native test could not occupy blocking workers";
      elsif item /= null then
        Free_Blocking_Item (item);
        raise Program_Error with
          "File Dialog native test submission did not transfer ownership";
      end if;
    end loop;

    for attempt in 1 .. 5_000 loop
      pragma Unreferenced (attempt);
      exit when gate.entered_count = TEST_BLOCKING_WORKERS;
      delay 0.001;
    end loop;

    if gate.entered_count /= TEST_BLOCKING_WORKERS then
      raise Program_Error with
        "File Dialog native test timed out occupying blocking workers";
    end if;
  exception
    when others =>
      if item /= null then
        Free_Blocking_Item (item);
      end if;
      gate.release_all;
      raise;
  end occupy_blocking_workers;

  procedure wait_for_state
    (fixture  : in out Test_Fixture;
     expected : State.Listing_State;
     settled  : Boolean := True)
  is
  begin
    for attempt in 1 .. 5_000 loop
      pragma Unreferenced (attempt);
      if Dialog_Tester.listing_state_for_test (fixture.dialog) = expected and then
         (not settled or else
          (not Dialog_Tester.filesystem_work_in_flight_for_test (fixture.dialog) and then
           not Dialog_Tester.validation_work_in_flight_for_test (fixture.dialog)))
      then
        -- Give the Session one ordinary processing opportunity after the
        -- final logical publication before this scenario continues.
        pump_session (fixture);
        return;
      end if;
      pump_session (fixture);
      delay 0.001;
    end loop;

    raise Program_Error with
      "File Dialog native test timed out waiting for listing state";
  end wait_for_state;

  procedure wait_for_completion
    (fixture : in out Test_Fixture;
     probe   : Completion_Probe)
  is
  begin
    for attempt in 1 .. 5_000 loop
      pragma Unreferenced (attempt);
      if probe.count > 0 then
        return;
      end if;
      pump_session (fixture);
      delay 0.001;
    end loop;

    raise Program_Error with
      "File Dialog native test timed out waiting for completion";
  end wait_for_completion;

  function find_entry
    (dialog : Guiyom.Widget.Window.Handle;
     label  : String) return Natural
  is
    count : constant Natural := Dialog_Tester.entry_count_for_test (dialog);
  begin
    for index in 1 .. count loop
      if Dialog_Tester.entry_label_for_test (dialog, index) = label then
        return index;
      end if;
    end loop;
    return 0;
  end find_entry;

  procedure dispatch_enter
    (list : not null Guiyom.Widget.List_View.List_View_Access)
  is
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key  =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Enter, others => <>),
          others => <>),
       others => <>);
  begin
    Guiyom.Widget.Widget_Access(list).dispatch_event
      (Guiyom.Events.Key_Press, press'Access);
  end dispatch_enter;

  procedure click_button
    (button : not null Guiyom.Widget.Button.Button_Access)
  is
    press : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>),
       others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Release,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>),
       others => <>);
  begin
    Guiyom.Widget.Widget_Access(button).dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'Access);
    Guiyom.Widget.Widget_Access(button).dispatch_event
      (Guiyom.Events.Mouse_Button_Release, release'Access);
  end click_button;

  procedure set_filename
    (dialog : Guiyom.Widget.Window.Handle;
     text   : String)
  is
  begin
    declare
      field : constant Guiyom.Widget.Text_Field.Text_Field_Access :=
        Dialog_Tester.retain_filename_field_for_test (dialog);
    begin
      begin
        field.set_text (text);
      exception
        when others =>
          Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(field));
          raise;
      end;
      Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(field));
    end;
  end set_filename;

  procedure activate_primary (dialog : Guiyom.Widget.Window.Handle)
  is
  begin
    declare
      primary : constant Guiyom.Widget.Button.Button_Access :=
        Dialog_Tester.retain_primary_button_for_test (dialog);
    begin
      begin
        click_button (primary);
      exception
        when others =>
          Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(primary));
          raise;
      end;
      Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(primary));
    end;
  end activate_primary;

  procedure enter_filename_incrementally
    (dialog : Guiyom.Widget.Window.Handle;
     text   : String)
  is
    field : constant Guiyom.Widget.Text_Field.Text_Field_Access :=
      Dialog_Tester.retain_filename_field_for_test (dialog);
  begin
    begin
      for value of text loop
        field.commit_text (String'(1 => value));
      end loop;

      if field.get_text /= text then
        raise Program_Error with
          "File Dialog native test incremental filename input mismatch";
      end if;
    exception
      when others =>
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(field));
        raise;
    end;
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(field));
  end enter_filename_incrementally;

  -- Completion is published only after logical Window destruction. These
  -- Event Source tests must not pump Session here: retirement itself must
  -- still cross the production Event Source callback.
  procedure wait_for_completion_without_session_dispatch
    (probe    : Completion_Probe;
     expected : Completion_Count;
     attempts : Positive := 5_000)
  is
  begin
    for attempt in 1 .. attempts loop
      pragma Unreferenced (attempt);
      declare
        observed : constant Completion_Count := probe.count;
      begin
        if observed = expected then
          return;
        elsif observed > expected then
          raise Program_Error with
            "File Dialog published duplicate terminal completion";
        end if;
      end;
      delay 0.001;
    end loop;
    raise Program_Error with
      "File Dialog exact terminal completion did not arrive";
  end wait_for_completion_without_session_dispatch;

  procedure test_completion_wait_requires_exact_cycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    probe : Completion_Probe;
    stale_rejected : Boolean := False;
    duplicate_rejected : Boolean := False;
  begin
    probe.count := 1;
    begin
      wait_for_completion_without_session_dispatch (probe, 2, attempts => 1);
    exception
      when failure : Program_Error =>
        if Ada.Exceptions.Exception_Message (failure) /=
          "File Dialog exact terminal completion did not arrive"
        then
          raise;
        end if;
        stale_rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, stale_rejected,
       "An earlier cycle's completion must not satisfy the next cycle wait.");

    probe.count := 2;
    wait_for_completion_without_session_dispatch (probe, 2, attempts => 1);
    Clair.Test.Assertions.assert_true
      (reporter, probe.count = 2,
       "Exact completion must return without mutating the observed count.");

    probe.count := 3;
    begin
      wait_for_completion_without_session_dispatch (probe, 2, attempts => 1);
    exception
      when failure : Program_Error =>
        if Ada.Exceptions.Exception_Message (failure) /=
          "File Dialog published duplicate terminal completion"
        then
          raise;
        end if;
        duplicate_rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, duplicate_rejected,
       "A duplicate completion must reject instead of satisfying the wait.");
  end test_completion_wait_requires_exact_cycle;

  procedure test_native_listing_navigation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : constant String :=
      "build/tmp/guiyom-file-dialog-native-" & image (Natural(getpid));
    absolute_root : UString.Unbounded_String;
    child_path    : UString.Unbounded_String;
    fixture       : Test_Fixture;
    probe         : aliased Completion_Probe;
    list          : Guiyom.Widget.List_View.List_View_Access := null;
    up            : Guiyom.Widget.Button.Button_Access := null;
    cancel        : Guiyom.Widget.Button.Button_Access := null;
    child_index   : Natural;

    procedure cleanup is
    begin
      if list /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(list));
        list := null;
      end if;
      if up /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(up));
        up := null;
      end if;
      if cancel /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(cancel));
        cancel := null;
      end if;
      finalize (fixture);
      if Ada.Directories.Exists (root) then
        Ada.Directories.Delete_Tree (root);
      end if;
    end cleanup;
  begin
    Ada.Directories.Create_Path ("build/tmp");
    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
    Ada.Directories.Create_Directory (root);
    Ada.Directories.Create_Directory (root & "/child");
    create_file (root & "/child/inside.txt");
    for index in 1 .. 140 loop
      create_file (root & "/item-" & image(index));
    end loop;

    absolute_root := UString.To_Unbounded_String (Ada.Directories.Full_Name(root));
    child_path := UString.To_Unbounded_String
      (UString.To_String(absolute_root) & "/child");

    initialize (fixture);
    fixture.dialog := Dialog.create
      (parent            => fixture.parent,
       dialog_mode       => Dialog.Open_File,
       initial_directory => Dialog.make_posix_path (UString.To_String(absolute_root)),
       completion        => on_completion'Access,
       user_data         => probe'Address);
    fixture.dialog_live := True;

    wait_for_state (fixture, State.Ready);
    Clair.Test.Assertions.assert_true
      (reporter,
       Dialog_Tester.entry_count_for_test (fixture.dialog) = 141,
       "Native File Dialog must publish every entry across multiple bounded batches.");

    child_index := find_entry (fixture.dialog, "child");
    Clair.Test.Assertions.assert_true
      (reporter,
       child_index > 0,
       "Native File Dialog must expose the enumerated child directory.");

    list := Dialog_Tester.retain_list_for_test (fixture.dialog);
    list.set_selected_index (child_index);
    dispatch_enter (list);
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(list));
    list := null;

    wait_for_state (fixture, State.Ready);
    Clair.Test.Assertions.assert_true
      (reporter,
       State.posix_bytes_of
         (Dialog_Tester.current_directory_for_test (fixture.dialog)) =
           UString.To_String(child_path) and then
       Dialog_Tester.entry_count_for_test (fixture.dialog) = 1 and then
       Dialog_Tester.parent_available_for_test (fixture.dialog),
       "Native child activation must advance one canonical generation and expose its parent.");

    up := Dialog_Tester.retain_up_button_for_test (fixture.dialog);
    click_button (up);
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(up));
    up := null;

    wait_for_state (fixture, State.Ready);
    Clair.Test.Assertions.assert_true
      (reporter,
       State.posix_bytes_of
         (Dialog_Tester.current_directory_for_test (fixture.dialog)) =
           UString.To_String(absolute_root) and then
       Dialog_Tester.entry_count_for_test (fixture.dialog) = 141,
       "Native Up must recompute and enumerate the exact lexical parent directory.");

    cancel := Dialog_Tester.retain_cancel_button_for_test (fixture.dialog);
    click_button (cancel);
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(cancel));
    cancel := null;
    fixture.dialog_live := False;
    fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;

    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 1 and then probe.kind = Dialog.Cancelled,
       "Native File Dialog cancellation must publish exactly one terminal result.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_native_listing_navigation;

  procedure test_native_missing_directory
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : constant String :=
      "build/tmp/guiyom-file-dialog-native-missing-" &
      image (Natural(getpid));
    absolute_root : UString.Unbounded_String;
    fixture       : Test_Fixture;
    probe         : aliased Completion_Probe;
    cancel        : Guiyom.Widget.Button.Button_Access := null;

    procedure cleanup is
    begin
      if cancel /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(cancel));
        cancel := null;
      end if;
      finalize (fixture);
      if Ada.Directories.Exists (root) then
        Ada.Directories.Delete_Tree (root);
      end if;
    end cleanup;
  begin
    Ada.Directories.Create_Path ("build/tmp");
    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
    Ada.Directories.Create_Directory (root);
    absolute_root := UString.To_Unbounded_String (Ada.Directories.Full_Name(root));
    Ada.Directories.Delete_Directory (root);

    initialize (fixture);
    fixture.dialog := Dialog.create
      (parent            => fixture.parent,
       dialog_mode       => Dialog.Open_File,
       initial_directory => Dialog.make_posix_path (UString.To_String(absolute_root)),
       completion        => on_completion'Access,
       user_data         => probe'Address);
    fixture.dialog_live := True;

    wait_for_state (fixture, State.Failed);
    Clair.Test.Assertions.assert_true
      (reporter,
       Dialog_Tester.entry_count_for_test (fixture.dialog) = 0 and then
       Dialog_Tester.feedback_visible_for_test (fixture.dialog),
       "A vanished native directory must settle as an empty visible failure.");

    cancel := Dialog_Tester.retain_cancel_button_for_test (fixture.dialog);
    click_button (cancel);
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(cancel));
    cancel := null;
    fixture.dialog_live := False;
    fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;

    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 1 and then probe.kind = Dialog.Cancelled,
       "A failed native listing must remain safely cancellable exactly once.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_native_missing_directory;

  procedure test_native_directory_activation_revalidates
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : constant String :=
      "build/tmp/guiyom-file-dialog-native-revalidate-nav-" &
      image (Natural(getpid));
    child : constant String := root & "/child";
    absolute_root : UString.Unbounded_String;
    fixture : Test_Fixture;
    probe   : aliased Completion_Probe;
    list    : Guiyom.Widget.List_View.List_View_Access := null;
    cancel  : Guiyom.Widget.Button.Button_Access := null;
    child_index : Natural;

    procedure cleanup is
    begin
      if list /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(list));
        list := null;
      end if;
      if cancel /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(cancel));
        cancel := null;
      end if;
      finalize (fixture);
      if Ada.Directories.Exists (root) then
        Ada.Directories.Delete_Tree (root);
      end if;
    end cleanup;
  begin
    Ada.Directories.Create_Path ("build/tmp");
    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
    Ada.Directories.Create_Directory (root);
    Ada.Directories.Create_Directory (child);
    absolute_root := UString.To_Unbounded_String (Ada.Directories.Full_Name(root));

    initialize (fixture);
    fixture.dialog := Dialog.create
      (parent            => fixture.parent,
       dialog_mode       => Dialog.Open_File,
       initial_directory => Dialog.make_posix_path (UString.To_String(absolute_root)),
       completion        => on_completion'Access,
       user_data         => probe'Address);
    fixture.dialog_live := True;
    wait_for_state (fixture, State.Ready);

    child_index := find_entry (fixture.dialog, "child");
    if child_index = 0 then
      raise Program_Error with "native revalidation test lost child entry";
    end if;

    -- Change the already-enumerated directory into a file before activation.
    -- The stale listing kind must not authorize navigation.
    Ada.Directories.Delete_Directory (child);
    create_file (child);

    list := Dialog_Tester.retain_list_for_test (fixture.dialog);
    list.set_selected_index (child_index);
    dispatch_enter (list);
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(list));
    list := null;

    wait_for_state (fixture, State.Ready);
    child_index := find_entry (fixture.dialog, "child");
    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 0 and then
       State.posix_bytes_of
         (Dialog_Tester.current_directory_for_test (fixture.dialog)) =
           UString.To_String(absolute_root) and then
       child_index > 0 and then
       Dialog_Tester.entry_kind_for_test
         (fixture.dialog, Positive(child_index)) = State.File_Entry,
       "Directory activation must revalidate native kind before advancing navigation.");

    cancel := Dialog_Tester.retain_cancel_button_for_test (fixture.dialog);
    click_button (cancel);
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(cancel));
    cancel := null;
    fixture.dialog_live := False;
    fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_native_directory_activation_revalidates;

  procedure test_native_open_acceptance_revalidates
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : constant String :=
      "build/tmp/guiyom-file-dialog-native-revalidate-open-" &
      image (Natural(getpid));
    changed_path : constant String := root & "/changed.txt";
    good_path    : constant String := root & "/good.txt";
    absolute_root : UString.Unbounded_String;
    absolute_good : UString.Unbounded_String;
    fixture : Test_Fixture;
    probe   : aliased Completion_Probe;
    list    : Guiyom.Widget.List_View.List_View_Access := null;
    primary : Guiyom.Widget.Button.Button_Access := null;
    changed_index : Natural;
    good_index    : Natural;

    procedure release_controls is
    begin
      if list /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(list));
        list := null;
      end if;
      if primary /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(primary));
        primary := null;
      end if;
    end release_controls;

    procedure cleanup is
    begin
      release_controls;
      finalize (fixture);
      if Ada.Directories.Exists (root) then
        Ada.Directories.Delete_Tree (root);
      end if;
    end cleanup;
  begin
    Ada.Directories.Create_Path ("build/tmp");
    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
    Ada.Directories.Create_Directory (root);
    create_file (changed_path);
    create_file (good_path);
    absolute_root := UString.To_Unbounded_String (Ada.Directories.Full_Name(root));
    absolute_good := UString.To_Unbounded_String
      (UString.To_String(absolute_root) & "/good.txt");

    initialize (fixture);
    fixture.dialog := Dialog.create
      (parent            => fixture.parent,
       dialog_mode       => Dialog.Open_File,
       initial_directory => Dialog.make_posix_path (UString.To_String(absolute_root)),
       completion        => on_completion'Access,
       user_data         => probe'Address);
    fixture.dialog_live := True;
    wait_for_state (fixture, State.Ready);

    changed_index := find_entry (fixture.dialog, "changed.txt");
    if changed_index = 0 then
      raise Program_Error with "native Open revalidation test lost changed entry";
    end if;
    Ada.Directories.Delete_File (changed_path);
    Ada.Directories.Create_Directory (changed_path);

    list := Dialog_Tester.retain_list_for_test (fixture.dialog);
    list.set_selected_index (changed_index);
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(list));
    list := null;
    primary := Dialog_Tester.retain_primary_button_for_test (fixture.dialog);
    click_button (primary);
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(primary));
    primary := null;

    wait_for_state (fixture, State.Ready);
    changed_index := find_entry (fixture.dialog, "changed.txt");
    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 0 and then changed_index > 0 and then
       Dialog_Tester.entry_kind_for_test
         (fixture.dialog, Positive(changed_index)) = State.Directory_Entry,
       "Open acceptance must reject a file that changed into a directory and refresh its listing kind.");

    good_index := find_entry (fixture.dialog, "good.txt");
    if good_index = 0 then
      raise Program_Error with "native Open revalidation test lost good entry";
    end if;
    probe.check_reentry := True;
    probe.dialog_copy := fixture.dialog;
    probe.parent_copy := fixture.parent;

    list := Dialog_Tester.retain_list_for_test (fixture.dialog);
    list.set_selected_index (good_index);
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(list));
    list := null;
    primary := Dialog_Tester.retain_primary_button_for_test (fixture.dialog);
    click_button (primary);
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(primary));
    primary := null;

    wait_for_completion (fixture, probe);
    fixture.dialog_live := False;
    fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;
    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 1 and then probe.kind = Dialog.Accepted and then
       Dialog.posix_bytes_of (probe.path) = UString.To_String(absolute_good) and then
       probe.stale_dialog_rejected and then
       probe.parent_reentry_succeeded,
       "Open acceptance must retire copied dialog Handles before a reentrant callback and publish the freshly revalidated file.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_native_open_acceptance_revalidates;

  procedure test_native_select_acceptance_revalidates
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : constant String :=
      "build/tmp/guiyom-file-dialog-native-revalidate-select-" &
      image (Natural(getpid));
    changed_path : constant String := root & "/changed";
    good_path    : constant String := root & "/good";
    absolute_root : UString.Unbounded_String;
    absolute_good : UString.Unbounded_String;
    fixture : Test_Fixture;
    probe   : aliased Completion_Probe;
    list    : Guiyom.Widget.List_View.List_View_Access := null;
    primary : Guiyom.Widget.Button.Button_Access := null;
    changed_index : Natural;
    good_index    : Natural;

    procedure release_controls is
    begin
      if list /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(list));
        list := null;
      end if;
      if primary /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(primary));
        primary := null;
      end if;
    end release_controls;

    procedure cleanup is
    begin
      release_controls;
      finalize (fixture);
      if Ada.Directories.Exists (root) then
        Ada.Directories.Delete_Tree (root);
      end if;
    end cleanup;
  begin
    Ada.Directories.Create_Path ("build/tmp");
    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
    Ada.Directories.Create_Directory (root);
    Ada.Directories.Create_Directory (changed_path);
    Ada.Directories.Create_Directory (good_path);
    absolute_root := UString.To_Unbounded_String (Ada.Directories.Full_Name(root));
    absolute_good := UString.To_Unbounded_String
      (UString.To_String(absolute_root) & "/good");

    initialize (fixture);
    fixture.dialog := Dialog.create
      (parent            => fixture.parent,
       dialog_mode       => Dialog.Select_Directory,
       initial_directory => Dialog.make_posix_path (UString.To_String(absolute_root)),
       completion        => on_completion'Access,
       user_data         => probe'Address);
    fixture.dialog_live := True;
    wait_for_state (fixture, State.Ready);

    changed_index := find_entry (fixture.dialog, "changed");
    if changed_index = 0 then
      raise Program_Error with "native Select revalidation test lost changed entry";
    end if;
    Ada.Directories.Delete_Directory (changed_path);
    create_file (changed_path);

    list := Dialog_Tester.retain_list_for_test (fixture.dialog);
    list.set_selected_index (changed_index);
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(list));
    list := null;
    primary := Dialog_Tester.retain_primary_button_for_test (fixture.dialog);
    click_button (primary);
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(primary));
    primary := null;

    wait_for_state (fixture, State.Ready);
    changed_index := find_entry (fixture.dialog, "changed");
    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 0 and then changed_index > 0 and then
       Dialog_Tester.entry_kind_for_test
         (fixture.dialog, Positive(changed_index)) = State.File_Entry,
       "Select acceptance must reject a directory that changed into a file and refresh its listing kind.");

    good_index := find_entry (fixture.dialog, "good");
    if good_index = 0 then
      raise Program_Error with "native Select revalidation test lost good entry";
    end if;
    list := Dialog_Tester.retain_list_for_test (fixture.dialog);
    list.set_selected_index (good_index);
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(list));
    list := null;
    primary := Dialog_Tester.retain_primary_button_for_test (fixture.dialog);
    click_button (primary);
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(primary));
    primary := null;

    wait_for_completion (fixture, probe);
    fixture.dialog_live := False;
    fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;
    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 1 and then probe.kind = Dialog.Accepted and then
       Dialog.posix_bytes_of (probe.path) = UString.To_String(absolute_good),
       "Select acceptance must publish exactly the freshly revalidated directory.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_native_select_acceptance_revalidates;

  procedure test_native_save_new_candidate_revalidates
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : constant String :=
      "build/tmp/guiyom-file-dialog-native-save-new-" & image (Natural(getpid));
    absolute_root : UString.Unbounded_String;
    candidate     : UString.Unbounded_String;
    fixture : Test_Fixture;
    probe   : aliased Completion_Probe;

    procedure cleanup is
    begin
      finalize (fixture);
      if Ada.Directories.Exists (root) then
        Ada.Directories.Delete_Tree (root);
      end if;
    end cleanup;
  begin
    Ada.Directories.Create_Path ("build/tmp");
    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
    Ada.Directories.Create_Directory (root);
    absolute_root := UString.To_Unbounded_String (Ada.Directories.Full_Name(root));
    candidate := UString.To_Unbounded_String
      (UString.To_String(absolute_root) & "/new.txt");

    initialize (fixture);
    fixture.dialog := Dialog.create
      (parent            => fixture.parent,
       dialog_mode       => Dialog.Save_File,
       initial_directory => Dialog.make_posix_path (UString.To_String(absolute_root)),
       completion        => on_completion'Access,
       user_data         => probe'Address);
    fixture.dialog_live := True;
    wait_for_state (fixture, State.Ready);

    set_filename (fixture.dialog, "new.txt");
    activate_primary (fixture.dialog);
    wait_for_completion (fixture, probe);
    fixture.dialog_live := False;
    fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;

    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 1 and then probe.kind = Dialog.Accepted and then
       Dialog.posix_bytes_of (probe.path) = UString.To_String(candidate) and then
       not Ada.Directories.Exists (UString.To_String(candidate)),
       "Save must freshly validate an existing parent, accept a missing leaf, and never create the file itself.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_native_save_new_candidate_revalidates;

  procedure test_native_save_existing_file_requires_confirmation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : constant String :=
      "build/tmp/guiyom-file-dialog-native-save-existing-" & image (Natural(getpid));
    existing : constant String := root & "/existing.txt";
    absolute_root : UString.Unbounded_String;
    absolute_existing : UString.Unbounded_String;
    fixture : Test_Fixture;
    probe   : aliased Completion_Probe;
  begin
    Ada.Directories.Create_Path ("build/tmp");
    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
    Ada.Directories.Create_Directory (root);
    create_file (existing);
    absolute_root := UString.To_Unbounded_String (Ada.Directories.Full_Name(root));
    absolute_existing := UString.To_Unbounded_String
      (UString.To_String(absolute_root) & "/existing.txt");

    initialize (fixture);
    fixture.dialog := Dialog.create
      (parent            => fixture.parent,
       dialog_mode       => Dialog.Save_File,
       initial_directory => Dialog.make_posix_path (UString.To_String(absolute_root)),
       completion        => on_completion'Access,
       user_data         => probe'Address);
    fixture.dialog_live := True;
    wait_for_state (fixture, State.Ready);

    set_filename (fixture.dialog, "existing.txt");
    activate_primary (fixture.dialog);
    wait_for_state (fixture, State.Ready);

    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 0 and then
       Dialog_Tester.save_confirmation_active_for_test (fixture.dialog) and then
       Ada.Directories.Exists (existing),
       "The first Save activation for an existing file must publish confirmation without accepting or mutating it.");

    Ada.Directories.Delete_File (existing);
    Ada.Directories.Create_Directory (existing);
    activate_primary (fixture.dialog);
    wait_for_state (fixture, State.Ready);
    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 0 and then
       not Dialog_Tester.save_confirmation_active_for_test (fixture.dialog) and then
       Dialog_Tester.feedback_visible_for_test (fixture.dialog),
       "The confirmation activation must revalidate again and reject a file that became a directory.");

    Ada.Directories.Delete_Directory (existing);
    create_file (existing);
    activate_primary (fixture.dialog);
    wait_for_state (fixture, State.Ready);
    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 0 and then
       Dialog_Tester.save_confirmation_active_for_test (fixture.dialog),
       "After replacement eligibility changes, Save must establish a new explicit confirmation before accepting.");

    activate_primary (fixture.dialog);
    wait_for_completion (fixture, probe);
    fixture.dialog_live := False;
    fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;

    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 1 and then probe.kind = Dialog.Accepted and then
       Dialog.posix_bytes_of (probe.path) = UString.To_String(absolute_existing) and then
       Ada.Directories.Exists (existing),
       "A fresh confirmation activation must accept the still-existing file without writing it.");

    finalize (fixture);
    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
  exception
    when others =>
      finalize (fixture);
      if Ada.Directories.Exists (root) then
        Ada.Directories.Delete_Tree (root);
      end if;
      raise;
  end test_native_save_existing_file_requires_confirmation;

  procedure test_repeated_native_save_text_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    CYCLES : constant Positive := 64;
    root : constant String :=
      "build/tmp/guiyom-file-dialog-native-save-repeat-" &
      image (Natural(getpid));
    existing : constant String := root & "/existing.txt";
    absolute_root : UString.Unbounded_String;
    absolute_existing : UString.Unbounded_String;
    fixture      : Test_Fixture;
    probe        : aliased Completion_Probe;
    main_loop    : aliased Clair.Event_Loop.Context;
    event_source : Guiyom.Session.Event_Source.Context;
    loop_ready   : Boolean := False;
    source_ready : Boolean := False;

    procedure cleanup is
      status : Clair.Status.Code;
    begin
      if source_ready then
        status := Guiyom.Event_Loop_Test_Support.unregister_or_fail_stop (event_source);
        if status /= Clair.Status.OK then
          raise Program_Error with
            "Repeated native Save Event Source removal failed";
        end if;
        source_ready := False;
      end if;

      finalize (fixture);

      if loop_ready then
        status := Clair.Event_Loop.finalize (main_loop);
        if status /= Clair.Status.OK then
          raise Program_Error with
            "Repeated native Save Event Loop finalization failed";
        end if;
        loop_ready := False;
      end if;

      if Ada.Directories.Exists (root) then
        Ada.Directories.Delete_Tree (root);
      end if;
    end cleanup;

  begin
    Ada.Directories.Create_Path ("build/tmp");
    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
    Ada.Directories.Create_Directory (root);
    create_file (existing);
    absolute_root := UString.To_Unbounded_String (Ada.Directories.Full_Name(root));
    absolute_existing := UString.To_Unbounded_String
      (UString.To_String(absolute_root) & "/existing.txt");

    declare
      status : Clair.Status.Code;
    begin
      status := Clair.Event_Loop.initialize (main_loop);
      if status /= Clair.Status.OK then
        raise Program_Error with
          "Repeated native Save Event Loop initialization failed";
      end if;
      loop_ready := True;
    end;

    initialize (fixture);
    declare
      status : Clair.Status.Code;
    begin
      source_ready := True; -- Cleanup obligation includes failed registration.
      status := Guiyom.Session.Event_Source.register
        (event_source,
         main_loop'Unchecked_Access,
         fixture.session'Unchecked_Access);
      if status /= Clair.Status.OK then
        raise Program_Error with
          "Repeated native Save Event Source registration failed";
      end if;
    end;

    for iteration in 1 .. CYCLES loop
      fixture.dialog := Dialog.create
        (parent            => fixture.parent,
         dialog_mode       => Dialog.Save_File,
         initial_directory =>
           Dialog.make_posix_path (UString.To_String(absolute_root)),
         completion        => on_completion'Access,
         user_data         => probe'Address);
      fixture.dialog_live := True;
      wait_for_state (fixture, State.Ready);

      enter_filename_incrementally (fixture.dialog, "existing.txt");
      activate_primary (fixture.dialog);
      wait_for_state (fixture, State.Ready);
      if probe.count /= Completion_Count(iteration - 1) or else
         not Dialog_Tester.save_confirmation_active_for_test (fixture.dialog)
      then
        raise Program_Error with
          "Repeated native Save cycle lost first-activation confirmation";
      end if;

      activate_primary (fixture.dialog);
      wait_for_completion_without_session_dispatch
        (probe, Completion_Count(iteration));
      -- The exact callback witnesses logical destruction; do not attempt
      -- another destroy if the subsequent retirement oracle fails.
      fixture.dialog_live := False;
      fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;
      wait_for_retirement_through_event_source
        (fixture.session, main_loop, expected_window_count => 1);

      if probe.count /= Completion_Count(iteration) or else
         probe.kind /= Dialog.Accepted or else
         Dialog.posix_bytes_of (probe.path) /=
           UString.To_String(absolute_existing)
      then
        raise Program_Error with
          "Repeated native Save text lifecycle lost exact terminal completion";
      end if;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = Completion_Count(CYCLES),
       "Repeated incremental Save text/confirm/destroy cycles must preserve Text_Field and worker lifecycle through every terminal completion.");

    cleanup;
  exception
    when original : others =>
      -- Keep the causative failure even if terminal cleanup fails.
      begin
        cleanup;
      exception
        when secondary : others =>
          begin
            Ada.Text_IO.Put_Line
              (Ada.Text_IO.Standard_Error,
               "File Dialog cleanup failure: " &
               Ada.Exceptions.Exception_Name (secondary) & ": " &
               Ada.Exceptions.Exception_Message (secondary));
          exception
            when others => null; -- Diagnostic I/O cannot replace primary failure.
          end;
      end;
      Ada.Exceptions.Reraise_Occurrence (original);
  end test_repeated_native_save_text_lifecycle;

  procedure test_xcb_event_source_save_retirement
    (reporter : in out Clair.Test.Reporter.Context)
  is
    CYCLES : constant Positive := 64;
    root : constant String :=
      "build/tmp/guiyom-file-dialog-xcb-save-repeat-" &
      image (Natural(getpid));
    existing : constant String := root & "/existing.txt";
    absolute_root : UString.Unbounded_String;
    absolute_existing : UString.Unbounded_String;
    session      : aliased Guiyom.Session.Context;
    parent       : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    xcb_dialog   : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    probe        : aliased Completion_Probe;
    main_loop    : aliased Clair.Event_Loop.Context;
    event_source : Guiyom.Session.Event_Source.Context;
    display      : access Guiyom.Display.Context'class := null;
    loop_ready   : Boolean := False;
    session_ready : Boolean := False;
    source_ready : Boolean := False;
    dialog_live  : Boolean := False;

    procedure cleanup is
      status : Clair.Status.Code;
    begin
      if dialog_live and then not xcb_dialog.is_null then
        Guiyom.Widget.Window.destroy (xcb_dialog);
        dialog_live := False;
      end if;
      xcb_dialog := Guiyom.Widget.Window.NULL_HANDLE;

      if not parent.is_null then
        Guiyom.Widget.Window.destroy (parent);
      end if;

      if source_ready then
        status := Guiyom.Event_Loop_Test_Support.unregister_or_fail_stop (event_source);
        if status /= Clair.Status.OK then
          raise Program_Error with
            "XCB File Dialog Event Source removal failed";
        end if;
        source_ready := False;
      end if;

      if session_ready then
        Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        session_ready := False;
      end if;

      if loop_ready then
        status := Clair.Event_Loop.finalize (main_loop);
        if status /= Clair.Status.OK then
          raise Program_Error with
            "XCB File Dialog Event Loop finalization failed";
        end if;
        loop_ready := False;
      end if;

      if Ada.Directories.Exists (root) then
        Ada.Directories.Delete_Tree (root);
      end if;
    end cleanup;

    procedure wait_for_ready_without_session_dispatch is
      ready : Boolean := False;
    begin
      for attempt in 1 .. 5_000 loop
        pragma Unreferenced (attempt);
        ready := Dialog_Tester.listing_state_for_test (xcb_dialog) = State.Ready and then
          not Dialog_Tester.filesystem_work_in_flight_for_test (xcb_dialog) and then
          not Dialog_Tester.validation_work_in_flight_for_test (xcb_dialog);
        exit when ready;
        delay 0.001;
      end loop;
      if not ready then
        raise Program_Error with
          "XCB File Dialog worker state did not settle";
      end if;
    end wait_for_ready_without_session_dispatch;

  begin
    if not Ada.Environment_Variables.Exists ("DISPLAY") or else
       Ada.Environment_Variables.Value ("DISPLAY")'Length = 0
    then
      Clair.Test.Assertions.assert_true
        (reporter,
         True,
         "XCB File Dialog Event Source lifecycle requires an X11 display.");
      return;
    end if;

    Ada.Directories.Create_Path ("build/tmp");
    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
    Ada.Directories.Create_Directory (root);
    create_file (existing);
    absolute_root := UString.To_Unbounded_String (Ada.Directories.Full_Name(root));
    absolute_existing := UString.To_Unbounded_String
      (UString.To_String(absolute_root) & "/existing.txt");

    declare
      status : Clair.Status.Code;
    begin
      status := Clair.Event_Loop.initialize (main_loop);
      if status /= Clair.Status.OK then
        raise Program_Error with
          "XCB File Dialog Event Loop initialization failed";
      end if;
      loop_ready := True;
    end;

    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    session_ready := True;
    display := Guiyom.Session.Tester.get_display_for_test (session);
    if display = null or else display.all not in Guiyom.Display.XCB.Context'class then
      raise Program_Error with
        "XCB File Dialog lifecycle requires the XCB Display instance";
    end if;

    declare
      status : Clair.Status.Code;
    begin
      source_ready := True; -- Cleanup obligation includes failed registration.
      status := Guiyom.Session.Event_Source.register
        (event_source, main_loop'Unchecked_Access, session'Unchecked_Access);
      if status /= Clair.Status.OK then
        raise Program_Error with
          "XCB File Dialog Event Source registration failed";
      end if;
    end;

    parent := Guiyom.Widget.Window.create
                (context             => session'Unchecked_Access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(800),
                    height => Guiyom.Extent(600)),
                 title               => "XCB File Dialog lifecycle parent");

    for iteration in 1 .. CYCLES loop
      xcb_dialog := Dialog.create
        (parent            => parent,
         dialog_mode       => Dialog.Save_File,
         initial_directory =>
           Dialog.make_posix_path (UString.To_String(absolute_root)),
         completion        => on_completion'Access,
         user_data         => probe'Address);
      dialog_live := True;
      wait_for_ready_without_session_dispatch;

      enter_filename_incrementally (xcb_dialog, "existing.txt");
      declare
        field : Guiyom.Widget.Text_Field.Text_Field_Access :=
          Dialog_Tester.retain_filename_field_for_test (xcb_dialog);
        field_widget : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(field);
      begin
        if field = null then
          raise Program_Error with
            "XCB File Dialog Save cycle requires a filename field";
        end if;
        xcb_dialog.request_widget_focus (field_widget);
        if not field_widget.all.is_focused then
          raise Program_Error with
            "XCB File Dialog filename field did not accept focus";
        end if;
        Guiyom.Widget.release_live (field_widget);
        field_widget := null;
        field := null;
      exception
        when others =>
          if field_widget /= null then
            Guiyom.Widget.release_live (field_widget);
          end if;
          raise;
      end;

      activate_primary (xcb_dialog);
      wait_for_ready_without_session_dispatch;
      if probe.count /= Completion_Count(iteration - 1) or else
         not Dialog_Tester.save_confirmation_active_for_test (xcb_dialog)
      then
        raise Program_Error with
          "XCB File Dialog Save cycle lost first-activation confirmation";
      end if;

      declare
        fake_xid : constant Interfaces.C.unsigned :=
          Interfaces.C.unsigned (16#7F00_0000# + iteration);
        low_level_handle : constant Guiyom.Window_Handle := xcb_dialog.get_handle;
      begin
        Guiyom.Display.XCB.Tester.register_xid_for_test
          (Guiyom.Display.XCB.Context(display.all), fake_xid, low_level_handle);
        -- Queue one native key release through the real XCB projection path, but
        -- deliberately leave it undispatched. The validation worker will accept
        -- Save and destroy the dialog first; the production Event Source must then
        -- reject this stale input safely while also draining retirement/GC work.
        Guiyom.Display.XCB.Tester.process_key_event_for_test
          (Guiyom.Display.XCB.Context(display.all),
           fake_xid,
           detail    => Interfaces.C.unsigned_char(38),
           raw_state => Interfaces.C.unsigned_short(0),
           pressed   => False);
        Guiyom.Display.XCB.Tester.process_focus_out_event_for_test
          (Guiyom.Display.XCB.Context(display.all), low_level_handle);
      end;

      activate_primary (xcb_dialog);
      wait_for_completion_without_session_dispatch
        (probe, Completion_Count(iteration));
      dialog_live := False;
      xcb_dialog := Guiyom.Widget.Window.NULL_HANDLE;
      wait_for_retirement_through_event_source
        (session, main_loop, expected_window_count => 1);
      Guiyom.Display.XCB.Tester.unregister_xid_for_test
        (Guiyom.Display.XCB.Context(display.all),
         Interfaces.C.unsigned (16#7F00_0000# + iteration));

      if probe.count /= Completion_Count(iteration) or else
         probe.kind /= Dialog.Accepted or else
         Dialog.posix_bytes_of (probe.path) /=
           UString.To_String(absolute_existing)
      then
        raise Program_Error with
          "XCB File Dialog Save cycle lost exact terminal completion";
      end if;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = Completion_Count(CYCLES),
       "XCB File Dialog worker completion must retire through the production " &
       "Session Event Source for every repeated Save cycle.");

    cleanup;
  exception
    when original : others =>
      -- Keep the causative failure even if terminal cleanup fails.
      begin
        cleanup;
      exception
        when secondary : others =>
          begin
            Ada.Text_IO.Put_Line
              (Ada.Text_IO.Standard_Error,
               "File Dialog cleanup failure: " &
               Ada.Exceptions.Exception_Name (secondary) & ": " &
               Ada.Exceptions.Exception_Message (secondary));
          exception
            when others => null; -- Diagnostic I/O cannot replace primary failure.
          end;
      end;
      Ada.Exceptions.Reraise_Occurrence (original);
  end test_xcb_event_source_save_retirement;

  procedure test_native_save_confirmation_is_candidate_scoped
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : constant String :=
      "build/tmp/guiyom-file-dialog-native-save-scope-" & image (Natural(getpid));
    first  : constant String := root & "/first.txt";
    second : constant String := root & "/second.txt";
    absolute_root   : UString.Unbounded_String;
    absolute_second : UString.Unbounded_String;
    fixture : Test_Fixture;
    probe   : aliased Completion_Probe;
    settled : Boolean := False;

    procedure cleanup is
    begin
      finalize (fixture);
      if Ada.Directories.Exists (root) then
        Ada.Directories.Delete_Tree (root);
      end if;
    end cleanup;
  begin
    Ada.Directories.Create_Path ("build/tmp");
    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
    Ada.Directories.Create_Directory (root);
    create_file (first);
    create_file (second);
    absolute_root := UString.To_Unbounded_String (Ada.Directories.Full_Name(root));
    absolute_second := UString.To_Unbounded_String
      (UString.To_String(absolute_root) & "/second.txt");

    initialize (fixture);
    fixture.dialog := Dialog.create
      (parent            => fixture.parent,
       dialog_mode       => Dialog.Save_File,
       initial_directory => Dialog.make_posix_path (UString.To_String(absolute_root)),
       completion        => on_completion'Access,
       user_data         => probe'Address);
    fixture.dialog_live := True;
    wait_for_state (fixture, State.Ready);

    set_filename (fixture.dialog, "first.txt");
    activate_primary (fixture.dialog);
    wait_for_state (fixture, State.Ready);
    if not Dialog_Tester.save_confirmation_active_for_test (fixture.dialog) then
      raise Program_Error with "Save confirmation scope test did not establish the first confirmation";
    end if;

    set_filename (fixture.dialog, "second.txt");
    activate_primary (fixture.dialog);
    for attempt in 1 .. 5_000 loop
      pragma Unreferenced (attempt);
      exit when probe.count > 0;
      if not Dialog_Tester.validation_work_in_flight_for_test (fixture.dialog) then
        settled := True;
        exit;
      end if;
      pump_session (fixture);
      delay 0.001;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 0 and then settled and then
       Dialog_Tester.save_confirmation_active_for_test (fixture.dialog),
       "Confirmation for one file must not authorize a different existing candidate; that candidate needs its own confirmation.");

    activate_primary (fixture.dialog);
    wait_for_completion (fixture, probe);
    fixture.dialog_live := False;
    fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;
    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 1 and then probe.kind = Dialog.Accepted and then
       Dialog.posix_bytes_of (probe.path) = UString.To_String(absolute_second),
       "The second candidate must be accepted only after its own explicit confirmation activation.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_native_save_confirmation_is_candidate_scoped;

  procedure test_native_save_directory_collision_is_rejected
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : constant String :=
      "build/tmp/guiyom-file-dialog-native-save-directory-" & image (Natural(getpid));
    occupied : constant String := root & "/occupied";
    absolute_root : UString.Unbounded_String;
    fixture : Test_Fixture;
    probe   : aliased Completion_Probe;
    cancel  : Guiyom.Widget.Button.Button_Access := null;

    procedure cleanup is
    begin
      if cancel /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(cancel));
        cancel := null;
      end if;
      finalize (fixture);
      if Ada.Directories.Exists (root) then
        Ada.Directories.Delete_Tree (root);
      end if;
    end cleanup;
  begin
    Ada.Directories.Create_Path ("build/tmp");
    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
    Ada.Directories.Create_Directory (root);
    Ada.Directories.Create_Directory (occupied);
    absolute_root := UString.To_Unbounded_String (Ada.Directories.Full_Name(root));

    initialize (fixture);
    fixture.dialog := Dialog.create
      (parent            => fixture.parent,
       dialog_mode       => Dialog.Save_File,
       initial_directory => Dialog.make_posix_path (UString.To_String(absolute_root)),
       completion        => on_completion'Access,
       user_data         => probe'Address);
    fixture.dialog_live := True;
    wait_for_state (fixture, State.Ready);

    set_filename (fixture.dialog, "occupied");
    activate_primary (fixture.dialog);
    wait_for_state (fixture, State.Ready);
    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 0 and then
       not Dialog_Tester.save_confirmation_active_for_test (fixture.dialog) and then
       Dialog_Tester.feedback_visible_for_test (fixture.dialog),
       "Save must reject a freshly observed directory collision instead of treating it as a replaceable file.");

    cancel := Dialog_Tester.retain_cancel_button_for_test (fixture.dialog);
    click_button (cancel);
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(cancel));
    cancel := null;
    fixture.dialog_live := False;
    fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;
    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 1 and then probe.kind = Dialog.Cancelled,
       "A rejected Save directory collision must remain exactly-once cancellable.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_native_save_directory_collision_is_rejected;

  procedure test_native_save_missing_parent_is_rejected
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : constant String :=
      "build/tmp/guiyom-file-dialog-native-save-parent-" & image (Natural(getpid));
    absolute_root : UString.Unbounded_String;
    fixture : Test_Fixture;
    probe   : aliased Completion_Probe;
    cancel  : Guiyom.Widget.Button.Button_Access := null;

    procedure cleanup is
    begin
      if cancel /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(cancel));
        cancel := null;
      end if;
      finalize (fixture);
      if Ada.Directories.Exists (root) then
        Ada.Directories.Delete_Tree (root);
      end if;
    end cleanup;
  begin
    Ada.Directories.Create_Path ("build/tmp");
    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
    Ada.Directories.Create_Directory (root);
    absolute_root := UString.To_Unbounded_String (Ada.Directories.Full_Name(root));

    initialize (fixture);
    fixture.dialog := Dialog.create
      (parent            => fixture.parent,
       dialog_mode       => Dialog.Save_File,
       initial_directory => Dialog.make_posix_path (UString.To_String(absolute_root)),
       completion        => on_completion'Access,
       user_data         => probe'Address);
    fixture.dialog_live := True;
    wait_for_state (fixture, State.Ready);
    Ada.Directories.Delete_Directory (root);

    set_filename (fixture.dialog, "new.txt");
    activate_primary (fixture.dialog);
    wait_for_state (fixture, State.Failed);
    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 0 and then Dialog_Tester.feedback_visible_for_test (fixture.dialog),
       "A missing Save parent directory must refresh to controlled failure instead of accepting an uncreatable leaf path.");

    cancel := Dialog_Tester.retain_cancel_button_for_test (fixture.dialog);
    click_button (cancel);
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(cancel));
    cancel := null;
    fixture.dialog_live := False;
    fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;
    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 1 and then probe.kind = Dialog.Cancelled,
       "A failed Save parent revalidation must remain exactly-once cancellable.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_native_save_missing_parent_is_rejected;

  procedure test_pending_validation_coalesces_to_latest_request
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : constant String :=
      "build/tmp/guiyom-file-dialog-native-validation-coalesce-" &
      image (Natural(getpid));
    first_path  : constant String := root & "/first.txt";
    latest_path : constant String := root & "/latest.txt";
    absolute_root   : UString.Unbounded_String;
    absolute_latest : UString.Unbounded_String;
    fixture : Test_Fixture;
    probe   : aliased Completion_Probe;
    gate    : aliased Blocking_Gate;
    list    : Guiyom.Widget.List_View.List_View_Access := null;
    primary : Guiyom.Widget.Button.Button_Access := null;
    first_index  : Natural;
    latest_index : Natural;

    procedure release_controls is
    begin
      if list /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(list));
        list := null;
      end if;
      if primary /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(primary));
        primary := null;
      end if;
    end release_controls;

    procedure cleanup is
    begin
      gate.release_all;
      release_controls;
      finalize (fixture);
      if Ada.Directories.Exists (root) then
        Ada.Directories.Delete_Tree (root);
      end if;
    end cleanup;
  begin
    Ada.Directories.Create_Path ("build/tmp");
    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
    Ada.Directories.Create_Directory (root);
    create_file (first_path);
    create_file (latest_path);
    absolute_root := UString.To_Unbounded_String (Ada.Directories.Full_Name(root));
    absolute_latest := UString.To_Unbounded_String
      (UString.To_String(absolute_root) & "/latest.txt");

    initialize (fixture);
    fixture.dialog := Dialog.create
      (parent            => fixture.parent,
       dialog_mode       => Dialog.Open_File,
       initial_directory => Dialog.make_posix_path (UString.To_String(absolute_root)),
       completion        => on_completion'Access,
       user_data         => probe'Address);
    fixture.dialog_live := True;
    wait_for_state (fixture, State.Ready);
    occupy_blocking_workers (fixture, gate);

    first_index := find_entry (fixture.dialog, "first.txt");
    latest_index := find_entry (fixture.dialog, "latest.txt");
    if first_index = 0 or else latest_index = 0 then
      raise Program_Error with "native validation coalescing test lost file entries";
    end if;

    list := Dialog_Tester.retain_list_for_test (fixture.dialog);
    list.set_selected_index (first_index);
    release_controls;
    primary := Dialog_Tester.retain_primary_button_for_test (fixture.dialog);
    click_button (primary);
    release_controls;

    Clair.Test.Assertions.assert_true
      (reporter,
       Dialog_Tester.validation_work_in_flight_for_test (fixture.dialog),
       "The first native validation request must own exactly one queued dialog worker.");

    list := Dialog_Tester.retain_list_for_test (fixture.dialog);
    list.set_selected_index (latest_index);
    release_controls;
    primary := Dialog_Tester.retain_primary_button_for_test (fixture.dialog);
    click_button (primary);
    release_controls;

    gate.release_all;
    wait_for_completion (fixture, probe);
    fixture.dialog_live := False;
    fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;

    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 1 and then probe.kind = Dialog.Accepted and then
       Dialog.posix_bytes_of (probe.path) = UString.To_String(absolute_latest),
       "Queued native validation must coalesce to the latest request without accepting stale selection authority.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_pending_validation_coalesces_to_latest_request;

  procedure test_cancel_while_validation_is_pending
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : constant String :=
      "build/tmp/guiyom-file-dialog-native-validation-cancel-" &
      image (Natural(getpid));
    file_path : constant String := root & "/file.txt";
    absolute_root : UString.Unbounded_String;
    fixture : Test_Fixture;
    probe   : aliased Completion_Probe;
    gate    : aliased Blocking_Gate;
    list    : Guiyom.Widget.List_View.List_View_Access := null;
    primary : Guiyom.Widget.Button.Button_Access := null;
    cancel  : Guiyom.Widget.Button.Button_Access := null;
    file_index : Natural;

    procedure release_controls is
    begin
      if list /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(list));
        list := null;
      end if;
      if primary /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(primary));
        primary := null;
      end if;
      if cancel /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(cancel));
        cancel := null;
      end if;
    end release_controls;

    procedure cleanup is
    begin
      gate.release_all;
      release_controls;
      finalize (fixture);
      if Ada.Directories.Exists (root) then
        Ada.Directories.Delete_Tree (root);
      end if;
    end cleanup;
  begin
    Ada.Directories.Create_Path ("build/tmp");
    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
    Ada.Directories.Create_Directory (root);
    create_file (file_path);
    absolute_root := UString.To_Unbounded_String (Ada.Directories.Full_Name(root));

    initialize (fixture);
    fixture.dialog := Dialog.create
      (parent            => fixture.parent,
       dialog_mode       => Dialog.Open_File,
       initial_directory => Dialog.make_posix_path (UString.To_String(absolute_root)),
       completion        => on_completion'Access,
       user_data         => probe'Address);
    fixture.dialog_live := True;
    wait_for_state (fixture, State.Ready);
    occupy_blocking_workers (fixture, gate);

    file_index := find_entry (fixture.dialog, "file.txt");
    if file_index = 0 then
      raise Program_Error with "native validation cancellation test lost file entry";
    end if;
    list := Dialog_Tester.retain_list_for_test (fixture.dialog);
    list.set_selected_index (file_index);
    release_controls;
    primary := Dialog_Tester.retain_primary_button_for_test (fixture.dialog);
    click_button (primary);
    release_controls;

    Clair.Test.Assertions.assert_true
      (reporter,
       Dialog_Tester.validation_work_in_flight_for_test (fixture.dialog),
       "Native acceptance validation must retain its bounded worker ownership while queued.");

    cancel := Dialog_Tester.retain_cancel_button_for_test (fixture.dialog);
    click_button (cancel);
    release_controls;
    fixture.dialog_live := False;
    fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;

    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 1 and then probe.kind = Dialog.Cancelled,
       "Cancel must win exactly once while native validation is still pending.");

    gate.release_all;
    finalize (fixture);
    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 1,
       "Late queued validation must not publish acceptance after dialog teardown.");

    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
  exception
    when others =>
      cleanup;
      raise;
  end test_cancel_while_validation_is_pending;

  procedure test_native_access_denied_listing
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : constant String :=
      "build/tmp/guiyom-file-dialog-native-denied-" & image (Natural(getpid));
    denied : constant String := root & "/denied";
    absolute_denied : UString.Unbounded_String;
    fixture : Test_Fixture;
    probe   : aliased Completion_Probe;
    cancel  : Guiyom.Widget.Button.Button_Access := null;
    restricted : Boolean := False;

    procedure cleanup is
    begin
      if cancel /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(cancel));
        cancel := null;
      end if;
      finalize (fixture);
      if restricted and then Ada.Directories.Exists (denied) then
        set_mode (denied, Interfaces.C.unsigned (8#700#));
        restricted := False;
      end if;
      if Ada.Directories.Exists (root) then
        Ada.Directories.Delete_Tree (root);
      end if;
    end cleanup;
  begin
    -- Effective root bypasses ordinary directory mode permission checks, so it
    -- cannot provide evidence for this POSIX access-denial path.
    if geteuid = 0 then
      Clair.Test.Assertions.assert_true
        (reporter,
         True,
         "Native File Dialog access-denial case is not meaningful for effective root.");
      return;
    end if;

    Ada.Directories.Create_Path ("build/tmp");
    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
    Ada.Directories.Create_Directory (root);
    Ada.Directories.Create_Directory (denied);
    create_file (denied & "/hidden.txt");
    absolute_denied := UString.To_Unbounded_String (Ada.Directories.Full_Name(denied));
    set_mode (denied, 0);
    restricted := True;

    initialize (fixture);
    fixture.dialog := Dialog.create
      (parent            => fixture.parent,
       dialog_mode       => Dialog.Open_File,
       initial_directory => Dialog.make_posix_path (UString.To_String(absolute_denied)),
       completion        => on_completion'Access,
       user_data         => probe'Address);
    fixture.dialog_live := True;

    wait_for_state (fixture, State.Failed);
    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 0 and then
       Dialog_Tester.entry_count_for_test (fixture.dialog) = 0 and then
       Dialog_Tester.feedback_visible_for_test (fixture.dialog),
       "A native directory denied to the process must fail closed with visible feedback and no selectable prefix.");

    set_mode (denied, Interfaces.C.unsigned (8#700#));
    restricted := False;
    cancel := Dialog_Tester.retain_cancel_button_for_test (fixture.dialog);
    click_button (cancel);
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(cancel));
    cancel := null;
    fixture.dialog_live := False;
    fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;

    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 1 and then probe.kind = Dialog.Cancelled,
       "A native access-denied failure must remain exactly-once cancellable.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_native_access_denied_listing;

  procedure test_repeated_native_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    CYCLES : constant Positive := 64;
    root : constant String :=
      "build/tmp/guiyom-file-dialog-native-repeat-" & image (Natural(getpid));
    absolute_root : UString.Unbounded_String;
    fixture : Test_Fixture;
    probe   : aliased Completion_Probe;
    cancel  : Guiyom.Widget.Button.Button_Access := null;

    procedure cleanup is
    begin
      if cancel /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(cancel));
        cancel := null;
      end if;
      finalize (fixture);
      if Ada.Directories.Exists (root) then
        Ada.Directories.Delete_Tree (root);
      end if;
    end cleanup;
  begin
    Ada.Directories.Create_Path ("build/tmp");
    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
    Ada.Directories.Create_Directory (root);
    create_file (root & "/stable.txt");
    absolute_root := UString.To_Unbounded_String (Ada.Directories.Full_Name(root));

    initialize (fixture);
    for iteration in 1 .. CYCLES loop
      fixture.dialog := Dialog.create
        (parent            => fixture.parent,
         dialog_mode       => Dialog.Open_File,
         initial_directory => Dialog.make_posix_path (UString.To_String(absolute_root)),
         completion        => on_completion'Access,
         user_data         => probe'Address);
      fixture.dialog_live := True;
      wait_for_state (fixture, State.Ready);

      if Dialog_Tester.entry_count_for_test (fixture.dialog) /= 1 or else
         Dialog_Tester.filesystem_work_in_flight_for_test (fixture.dialog) or else
         Dialog_Tester.validation_work_in_flight_for_test (fixture.dialog)
      then
        raise Program_Error with
          "Repeated native File Dialog cycle did not settle before cancellation";
      end if;

      cancel := Dialog_Tester.retain_cancel_button_for_test (fixture.dialog);
      click_button (cancel);
      Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(cancel));
      cancel := null;
      fixture.dialog_live := False;
      fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;

      Guiyom.Session.Tester.process_maintenance_opportunity_for_test
        (fixture.session);
      Guiyom.Session.Tester.process_widget_gc_for_test (fixture.session);

      if probe.count /= Completion_Count(iteration) or else
         probe.kind /= Dialog.Cancelled
      then
        raise Program_Error with
          "Repeated native File Dialog cycle lost exactly-once cancellation";
      end if;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = Completion_Count(CYCLES),
       "Repeated native create/load/cancel/destroy cycles must settle every cursor/worker handoff and publish exactly one cancellation each.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_repeated_native_lifecycle;

  procedure test_pending_navigation_coalesces_to_current_generation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : constant String :=
      "build/tmp/guiyom-file-dialog-native-pending-" &
      image (Natural(getpid));
    child : constant String := root & "/child";
    absolute_root  : UString.Unbounded_String;
    absolute_child : UString.Unbounded_String;
    fixture : Test_Fixture;
    probe   : aliased Completion_Probe;
    gate    : aliased Blocking_Gate;
    up      : Guiyom.Widget.Button.Button_Access := null;
    cancel  : Guiyom.Widget.Button.Button_Access := null;

    procedure cleanup is
    begin
      gate.release_all;
      if up /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(up));
        up := null;
      end if;
      if cancel /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(cancel));
        cancel := null;
      end if;
      finalize (fixture);
      if Ada.Directories.Exists (root) then
        Ada.Directories.Delete_Tree (root);
      end if;
    end cleanup;
  begin
    Ada.Directories.Create_Path ("build/tmp");
    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
    Ada.Directories.Create_Directory (root);
    Ada.Directories.Create_Directory (child);
    create_file (root & "/parent.txt");
    create_file (child & "/child.txt");
    absolute_root := UString.To_Unbounded_String
      (Ada.Directories.Full_Name(root));
    absolute_child := UString.To_Unbounded_String
      (Ada.Directories.Full_Name(child));

    initialize (fixture);
    occupy_blocking_workers (fixture, gate);

    fixture.dialog := Dialog.create
      (parent            => fixture.parent,
       dialog_mode       => Dialog.Open_File,
       initial_directory =>
         Dialog.make_posix_path (UString.To_String(absolute_child)),
       completion        => on_completion'Access,
       user_data         => probe'Address);
    fixture.dialog_live := True;

    Clair.Test.Assertions.assert_true
      (reporter,
       Dialog_Tester.listing_state_for_test (fixture.dialog) = State.Loading and then
       Dialog_Tester.filesystem_work_in_flight_for_test (fixture.dialog),
       "A queued native listing must retain exactly one in-flight dialog work owner.");

    up := Dialog_Tester.retain_up_button_for_test (fixture.dialog);
    click_button (up);
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(up));
    up := null;

    Clair.Test.Assertions.assert_true
      (reporter,
       State.posix_bytes_of
         (Dialog_Tester.current_directory_for_test (fixture.dialog)) =
           UString.To_String(absolute_root) and then
       Dialog_Tester.listing_state_for_test (fixture.dialog) = State.Loading and then
       Dialog_Tester.filesystem_work_in_flight_for_test (fixture.dialog),
       "Navigation while work is queued must advance the generation without submitting a second dialog job.");

    gate.release_all;
    wait_for_state (fixture, State.Ready);

    Clair.Test.Assertions.assert_true
      (reporter,
       State.posix_bytes_of
         (Dialog_Tester.current_directory_for_test (fixture.dialog)) =
           UString.To_String(absolute_root) and then
       find_entry (fixture.dialog, "parent.txt") > 0 and then
       find_entry (fixture.dialog, "child") > 0,
       "The delayed worker must enumerate only the current navigation generation.");

    cancel := Dialog_Tester.retain_cancel_button_for_test (fixture.dialog);
    click_button (cancel);
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(cancel));
    cancel := null;
    fixture.dialog_live := False;
    fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;

    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 1 and then probe.kind = Dialog.Cancelled,
       "Queued-generation navigation must remain terminally cancellable once.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_pending_navigation_coalesces_to_current_generation;

  procedure test_cancel_while_native_work_is_pending
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : constant String :=
      "build/tmp/guiyom-file-dialog-native-cancel-pending-" &
      image (Natural(getpid));
    absolute_root : UString.Unbounded_String;
    fixture : Test_Fixture;
    probe   : aliased Completion_Probe;
    gate    : aliased Blocking_Gate;
    cancel  : Guiyom.Widget.Button.Button_Access := null;

    procedure cleanup is
    begin
      gate.release_all;
      if cancel /= null then
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(cancel));
        cancel := null;
      end if;
      finalize (fixture);
      if Ada.Directories.Exists (root) then
        Ada.Directories.Delete_Tree (root);
      end if;
    end cleanup;
  begin
    Ada.Directories.Create_Path ("build/tmp");
    if Ada.Directories.Exists (root) then
      Ada.Directories.Delete_Tree (root);
    end if;
    Ada.Directories.Create_Directory (root);
    create_file (root & "/still-there.txt");
    absolute_root := UString.To_Unbounded_String
      (Ada.Directories.Full_Name(root));

    initialize (fixture);
    occupy_blocking_workers (fixture, gate);

    fixture.dialog := Dialog.create
      (parent            => fixture.parent,
       dialog_mode       => Dialog.Open_File,
       initial_directory =>
         Dialog.make_posix_path (UString.To_String(absolute_root)),
       completion        => on_completion'Access,
       user_data         => probe'Address);
    fixture.dialog_live := True;

    Clair.Test.Assertions.assert_true
      (reporter,
       Dialog_Tester.filesystem_work_in_flight_for_test (fixture.dialog),
       "Native listing must own its queued lifetime before cancellation.");

    cancel := Dialog_Tester.retain_cancel_button_for_test (fixture.dialog);
    click_button (cancel);
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(cancel));
    cancel := null;
    fixture.dialog_live := False;
    fixture.dialog := Guiyom.Widget.Window.NULL_HANDLE;

    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 1 and then probe.kind = Dialog.Cancelled,
       "Cancelling before worker execution must publish exactly one terminal result.");

    gate.release_all;
    cleanup;

    Clair.Test.Assertions.assert_true
      (reporter,
       probe.count = 1,
       "Late queued native work must not publish another application completion after teardown.");
  exception
    when failure : others =>
      declare
        primary : constant String :=
          Ada.Exceptions.Exception_Information (failure);
      begin
        begin
          cleanup;
        exception
          when cleanup_error : others =>
            raise Program_Error with primary & "; cleanup: " &
              Ada.Exceptions.Exception_Information (cleanup_error);
        end;
        raise;
      end;
  end test_cancel_while_native_work_is_pending;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog native bounded listing and navigation",
       test_native_listing_navigation'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog native missing-directory failure",
       test_native_missing_directory'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog native directory activation revalidation",
       test_native_directory_activation_revalidates'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog native Open acceptance revalidation",
       test_native_open_acceptance_revalidates'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog native Select acceptance revalidation",
       test_native_select_acceptance_revalidates'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog native Save missing candidate revalidation",
       test_native_save_new_candidate_revalidates'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog native Save existing-file confirmation",
       test_native_save_existing_file_requires_confirmation'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog exact cumulative completion wait",
       test_completion_wait_requires_exact_cycle'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog repeated native Save text lifecycle",
       test_repeated_native_save_text_lifecycle'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog XCB Event Source Save retirement lifecycle",
       test_xcb_event_source_save_retirement'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog native Save confirmation candidate scope",
       test_native_save_confirmation_is_candidate_scoped'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog native Save directory collision rejection",
       test_native_save_directory_collision_is_rejected'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog native Save missing-parent rejection",
       test_native_save_missing_parent_is_rejected'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog queued validation coalesces latest request",
       test_pending_validation_coalesces_to_latest_request'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog native cancellation before validation execution",
       test_cancel_while_validation_is_pending'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog native access-denied listing failure",
       test_native_access_denied_listing'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog repeated native lifecycle",
       test_repeated_native_lifecycle'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog queued navigation generation coalescing",
       test_pending_navigation_coalesces_to_current_generation'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "File Dialog native cancellation before worker execution",
       test_cancel_while_native_work_is_pending'Access);
  end run;

end Tests.File_Dialog_Native;

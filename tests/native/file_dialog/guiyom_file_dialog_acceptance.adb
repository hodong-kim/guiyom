-- ============================================================================
-- guiyom_file_dialog_acceptance.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with GNAT.OS_Lib;
with Ada.Command_Line;
with Ada.Environment_Variables;
with Ada.Exceptions;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Clair.Event_Loop;
with Clair.Status;
with Guiyom;
with Guiyom.Default_Runtime;
with Guiyom.Diagnostics;
with Guiyom.Events;
with Guiyom.Session;
with Guiyom.Session.Event_Source;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.File_Dialog;
with Guiyom.Widget.Label;
with Guiyom.Widget.Layout.Column;
with Guiyom.Widget.Window;
with Interfaces;
with File_Dialog_Acceptance_Delay_Work;
with System;
with System.Address_To_Access_Conversions;

procedure Guiyom_File_Dialog_Acceptance is

  package TIO renames Ada.Text_IO;
  package UString renames Ada.Strings.Unbounded;
  package Dialog renames Guiyom.Widget.File_Dialog;
  use type Clair.Status.Code;
  use type Dialog.Completion_Kind;
  use type Dialog.Native_Path_Kind;
  use type Guiyom.Default_Runtime.Runtime_Access;
  use type Guiyom.Diagnostics.Counter;
  use type Guiyom.Session.Context_Access;
  use type Guiyom.Widget.Button.Button_Access;
  use type Guiyom.Widget.Label.Label_Access;

  type Stage_Kind is
    (Open_Keyboard,
     Select_Constrained,
     Save_Replacement,
     Slow_Feedback,
     Missing_Feedback,
     Repeated_Lifecycle,
     Finished);

  REPEAT_TARGET : constant Positive := 3;
  SLOW_DELAY    : constant Duration := 4.0;

  protected type Progress_State is
    function stage return Stage_Kind;
    procedure advance (value : Stage_Kind);
    procedure note_repeat
      (remaining : out Natural;
       finished  : out Boolean);
    function repeat_count return Natural;
    procedure set_active (value : Guiyom.Widget.Window.Handle);
    procedure clear_active;
    function active return Guiyom.Widget.Window.Handle;
    procedure mark_failed;
    function failed return Boolean;
    procedure mark_aborted;
    function aborted return Boolean;
    procedure mark_completed;
    function completed return Boolean;
  private
    current_stage : Stage_Kind := Open_Keyboard;
    repeats       : Natural := 0;
    active_dialog : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    has_failed    : Boolean := False;
    is_aborted    : Boolean := False;
    is_completed  : Boolean := False;
  end Progress_State;

  protected body Progress_State is
    function stage return Stage_Kind is
    begin
      return current_stage;
    end stage;

    procedure advance (value : Stage_Kind) is
    begin
      current_stage := value;
    end advance;

    procedure note_repeat
      (remaining : out Natural;
       finished  : out Boolean) is
    begin
      if repeats = Natural'Last then
        raise Program_Error with
          "File Dialog acceptance repeat counter exhausted";
      end if;
      repeats := repeats + 1;
      finished := repeats >= REPEAT_TARGET;
      if finished then
        remaining := 0;
      else
        remaining := REPEAT_TARGET - repeats;
      end if;
    end note_repeat;

    function repeat_count return Natural is
    begin
      return repeats;
    end repeat_count;

    procedure set_active (value : Guiyom.Widget.Window.Handle) is
    begin
      active_dialog := value;
    end set_active;

    procedure clear_active is
    begin
      active_dialog := Guiyom.Widget.Window.NULL_HANDLE;
    end clear_active;

    function active return Guiyom.Widget.Window.Handle is
    begin
      return active_dialog;
    end active;

    procedure mark_failed is
    begin
      has_failed := True;
    end mark_failed;

    function failed return Boolean is
    begin
      return has_failed;
    end failed;

    procedure mark_aborted is
    begin
      is_aborted := True;
    end mark_aborted;

    function aborted return Boolean is
    begin
      return is_aborted;
    end aborted;

    procedure mark_completed is
    begin
      is_completed := True;
    end mark_completed;

    function completed return Boolean is
    begin
      return is_completed;
    end completed;
  end Progress_State;

  type Event_Loop_Access is access all Clair.Event_Loop.Context;

  type App_State is record
    progress    : Progress_State;
    event_loop  : Event_Loop_Access := null;
    session     : Guiyom.Session.Context_Access := null;
    parent      : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    instruction : Guiyom.Widget.Label.Label_Access := null;
    status      : Guiyom.Widget.Label.Label_Access := null;
    action      : Guiyom.Widget.Button.Button_Access := null;
    open_dir    : UString.Unbounded_String;
    open_file   : UString.Unbounded_String;
    deep_dir    : UString.Unbounded_String;
    deep_parent : UString.Unbounded_String;
    save_dir    : UString.Unbounded_String;
    save_file   : UString.Unbounded_String;
    missing_dir : UString.Unbounded_String;
  end record;

  package State_Conversions is new System.Address_To_Access_Conversions (App_State);
  subtype State_Pointer is State_Conversions.Object_Pointer;
  use type State_Pointer;

  function state_from_address (value : System.Address) return State_Pointer is
    result : constant State_Pointer := State_Conversions.To_Pointer (value);
  begin
    if result = null then
      raise Program_Error with "File Dialog acceptance callback state is null";
    end if;
    return result;
  end state_from_address;

  function env_path (name : String) return UString.Unbounded_String is
  begin
    if not Ada.Environment_Variables.Exists (name) then
      raise Program_Error with
        "File Dialog acceptance environment is missing " & name;
    end if;
    declare
      value : constant String := Ada.Environment_Variables.Value (name);
    begin
      if value'Length = 0 or else value (value'First) /= '/' then
        raise Program_Error with
          "File Dialog acceptance path is not absolute: " & name;
      end if;
      return UString.To_Unbounded_String (value);
    end;
  end env_path;

  procedure stop_with_failure
    (state   : State_Pointer;
     message : String) is
  begin
    state.progress.mark_failed;
    TIO.Put_Line (TIO.Standard_Error, "[FAIL] " & message);
    if state.status /= null then
      begin
        state.status.set_text ("FAIL: " & message);
      exception
        when others => null;
      end;
    end if;
    if state.action /= null then
      begin
        state.action.set_text ("Acceptance Failed");
      exception
        when others => null;
      end;
    end if;
    if state.event_loop /= null then
      declare
        ignored : constant Clair.Status.Code :=
          Clair.Event_Loop.quit (state.event_loop.all);
        pragma Unreferenced (ignored);
      begin
        null;
      end;
    end if;
  end stop_with_failure;

  procedure require_ok
    (result  : Clair.Status.Code;
     message : String) is
  begin
    if result /= Clair.Status.OK then
      raise Program_Error with message & ": " & result'image;
    end if;
  end require_ok;

  function accepted_path_matches
    (result   : Dialog.Completion;
     expected : UString.Unbounded_String) return Boolean is
  begin
    return result.kind = Dialog.Accepted and then
      Dialog.kind_of (result.path) = Dialog.Posix_Bytes and then
      Dialog.posix_bytes_of (result.path) = UString.To_String (expected);
  end accepted_path_matches;

  procedure show_ready_for_stage (state : State_Pointer) is
    stage : constant Stage_Kind := state.progress.stage;
    repeats : constant Natural := state.progress.repeat_count;
  begin
    case stage is
      when Open_Keyboard =>
        state.instruction.set_text
          ("Stage 1/6: Open File - keyboard-only selection.");
        state.status.set_text
          ("Press Down, then Enter to pass. Cancel/Close only retries Stage 1.");
        state.action.set_text ("Start Stage 1");

      when Select_Constrained =>
        state.instruction.set_text
          ("Stage 2/6: Select Directory - constrained layout.");
        state.status.set_text
          ("Resize/check; Up once; leave parent list unselected; Select passes. Cancel/Close retries.");
        state.action.set_text ("Start Stage 2");

      when Save_Replacement =>
        state.instruction.set_text
          ("Stage 3/6: Save File - replacement confirmation.");
        state.status.set_text
          ("Type existing.txt; Save twice to pass. Cancel/Close only retries Stage 3.");
        state.action.set_text ("Start Stage 3");

      when Slow_Feedback =>
        state.instruction.set_text
          ("Stage 4/6: Delayed listing - responsiveness check.");
        state.status.set_text
          ("Move/resize while loading; click one file once; it must only select; then Cancel.");
        state.action.set_text ("Start Stage 4");

      when Missing_Feedback =>
        state.instruction.set_text
          ("Stage 5/6: Missing directory - error feedback.");
        state.status.set_text
          ("Check the error message and responsiveness; then Cancel to pass.");
        state.action.set_text ("Start Stage 5");

      when Repeated_Lifecycle =>
        state.instruction.set_text
          ("Stage 6/6: Repeated open/cancel lifecycle.");
        state.status.set_text
          ("Open the dialog and click Cancel each time; completed:" & Natural'image (repeats));
        state.action.set_text ("Start Cycle " & Natural'image (repeats + 1));

      when Finished =>
        state.instruction.set_text ("All six File Dialog stages passed.");
        state.status.set_text
          ("Click Finish to verify backend diagnostics and clean Session teardown.");
        state.action.set_text ("Finish Acceptance");
    end case;
  end show_ready_for_stage;

  procedure print_scale (dialog : in out Guiyom.Widget.Window.Handle) is
    scales : constant Guiyom.Scale_Set := dialog.get_scales;
  begin
    TIO.Put_Line
      ("  observed display scale:" &
       Interfaces.Integer_64'image (scales.display_scale.numerator) & "/" &
       Interfaces.Integer_64'image (scales.display_scale.denominator) &
       ", text:" &
       Interfaces.Integer_64'image (scales.text_scale_factor.numerator) & "/" &
       Interfaces.Integer_64'image (scales.text_scale_factor.denominator));
  end print_scale;

  procedure occupy_blocking_workers (state : State_Pointer) is
  begin
    if state.session = null then
      raise Program_Error with
        "File Dialog acceptance has no Session for delayed listing";
    end if;
    File_Dialog_Acceptance_Delay_Work.occupy_pair
      (state.session.all, SLOW_DELAY);
  end occupy_blocking_workers;

  procedure on_completion
    (result    : Dialog.Completion;
     user_data : System.Address)
  is
    state : constant State_Pointer := state_from_address (user_data);
    stage : constant Stage_Kind := state.progress.stage;
    remaining : Natural := 0;
    repeats_finished : Boolean := False;
  begin
    state.progress.clear_active;

    if state.progress.failed or else state.progress.aborted then
      return;
    end if;

    if result.kind = Dialog.Cancelled and then
       stage in Open_Keyboard | Select_Constrained | Save_Replacement
    then
      TIO.Put_Line
        ("  Stage retry requested: Cancel/Close does not advance. Start the same stage again.");
      show_ready_for_stage (state);
      return;
    end if;

    case stage is
      when Open_Keyboard =>
        if not accepted_path_matches (result, state.open_file) then
          stop_with_failure
            (state, "Stage 1 did not accept the expected keyboard-selected file");
          return;
        end if;
        TIO.Put_Line ("  Stage 1 Open File keyboard acceptance: PASS");
        state.progress.advance (Select_Constrained);

      when Select_Constrained =>
        if not accepted_path_matches (result, state.deep_parent) then
          TIO.Put_Line
            ("  Stage 2 result did not match the instructed parent directory; retry Stage 2.");
          show_ready_for_stage (state);
          return;
        end if;
        TIO.Put_Line ("  Stage 2 constrained Select Directory acceptance: PASS");
        state.progress.advance (Save_Replacement);

      when Save_Replacement =>
        if not accepted_path_matches (result, state.save_file) then
          stop_with_failure
            (state, "Stage 3 did not accept the confirmed existing save file");
          return;
        end if;
        TIO.Put_Line ("  Stage 3 Save replacement confirmation: PASS");
        state.progress.advance (Slow_Feedback);

      when Slow_Feedback =>
        if result.kind /= Dialog.Cancelled then
          stop_with_failure
            (state, "Stage 4 delayed-listing dialog must be cancelled after review");
          return;
        end if;
        TIO.Put_Line ("  Stage 4 delayed listing responsiveness review: PASS");
        state.progress.advance (Missing_Feedback);

      when Missing_Feedback =>
        if result.kind /= Dialog.Cancelled then
          stop_with_failure
            (state, "Stage 5 missing-directory dialog must be cancelled after review");
          return;
        end if;
        TIO.Put_Line ("  Stage 5 missing-directory feedback review: PASS");
        state.progress.advance (Repeated_Lifecycle);

      when Repeated_Lifecycle =>
        if result.kind /= Dialog.Cancelled then
          stop_with_failure
            (state, "Stage 6 repeated-lifecycle dialog must be cancelled");
          return;
        end if;
        state.progress.note_repeat (remaining, repeats_finished);
        TIO.Put_Line
          ("  repeated open/cancel cycle: PASS; remaining" & Natural'image (remaining));
        if repeats_finished then
          state.progress.advance (Finished);
        end if;

      when Finished =>
        stop_with_failure (state, "unexpected completion after acceptance finished");
        return;
    end case;

    show_ready_for_stage (state);
  exception
    when error : others =>
      stop_with_failure
        (state, "completion callback failed: " & Ada.Exceptions.Exception_Message (error));
  end on_completion;

  procedure launch_dialog (state : State_Pointer) is
    stage  : constant Stage_Kind := state.progress.stage;
    dialog_window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
  begin
    case stage is
      when Open_Keyboard =>
        TIO.Put_Line ("[1/6] Open File - keyboard-only selection.");
        TIO.Put_Line ("  ACTION: Press Down once, then Enter. Do not click a file row.");
        TIO.Put_Line ("  CHECK : Long file name is readable; controls do not clip or overlap.");
        TIO.Put_Line ("  PASS  : Enter accepts the selected file and advances to Stage 2.");
        TIO.Put_Line ("  RETRY : Cancel or the FILE DIALOG close button repeats Stage 1 only.");
        dialog_window := Dialog.create
          (parent            => state.parent,
           dialog_mode       => Dialog.Open_File,
           initial_directory =>
             Dialog.make_posix_path (UString.To_String (state.open_dir)),
           completion        => on_completion'Unrestricted_Access,
           user_data         => State_Conversions.To_Address (state));

      when Select_Constrained =>
        TIO.Put_Line ("[2/6] Select Directory - constrained layout and Up navigation.");
        TIO.Put_Line ("  ACTION: Resize to about 440x280.");
        TIO.Put_Line ("  CHECK : Deep path, visible child row, and controls remain readable and usable.");
        TIO.Put_Line ("  ACTION: Click Up exactly once and wait for the parent listing.");
        TIO.Put_Line ("  CHECK : Leave the parent list unselected; do not click a row.");
        TIO.Put_Line ("  PASS  : Click Select to accept the current parent directory and advance.");
        TIO.Put_Line ("  RETRY : Cancel/Close or selecting another directory repeats Stage 2.");
        dialog_window := Dialog.create
          (parent            => state.parent,
           dialog_mode       => Dialog.Select_Directory,
           initial_directory =>
             Dialog.make_posix_path (UString.To_String (state.deep_dir)),
           completion        => on_completion'Unrestricted_Access,
           user_data         => State_Conversions.To_Address (state));

      when Save_Replacement =>
        TIO.Put_Line ("[3/6] Save File - existing-file replacement confirmation.");
        TIO.Put_Line ("  ACTION: Type exactly 'existing.txt' and click Save once.");
        TIO.Put_Line ("  CHECK : A replacement warning appears and the dialog stays open.");
        TIO.Put_Line ("  ACTION: Without changing the file name, click Save a second time.");
        TIO.Put_Line ("  CHECK : The second Save accepts the file and closes the dialog.");
        TIO.Put_Line ("  PASS  : The confirmed second Save advances to Stage 4.");
        TIO.Put_Line ("  RETRY : Cancel or the FILE DIALOG close button repeats Stage 3 only.");
        dialog_window := Dialog.create
          (parent            => state.parent,
           dialog_mode       => Dialog.Save_File,
           initial_directory =>
             Dialog.make_posix_path (UString.To_String (state.save_dir)),
           completion        => on_completion'Unrestricted_Access,
           user_data         => State_Conversions.To_Address (state));

      when Slow_Feedback =>
        TIO.Put_Line ("[4/6] Delayed native listing - responsiveness.");
        TIO.Put_Line ("  SETUP : Both Session workers are occupied for four seconds.");
        TIO.Put_Line ("  ACTION: While 'Loading directory...' is visible, move/resize the dialog.");
        TIO.Put_Line ("  CHECK : The window remains responsive during the delayed listing.");
        TIO.Put_Line ("  ACTION: After the list appears, click the file row exactly once.");
        TIO.Put_Line ("  CHECK : One click selects only; it must not close or accept the dialog.");
        TIO.Put_Line ("  FINISH: Cancel or close the FILE DIALOG. Either is the PASS path.");
        occupy_blocking_workers (state);
        dialog_window := Dialog.create
          (parent            => state.parent,
           dialog_mode       => Dialog.Open_File,
           initial_directory =>
             Dialog.make_posix_path (UString.To_String (state.open_dir)),
           completion        => on_completion'Unrestricted_Access,
           user_data         => State_Conversions.To_Address (state));

      when Missing_Feedback =>
        TIO.Put_Line ("[5/6] Missing directory - controlled error feedback.");
        TIO.Put_Line ("  CHECK : 'This location no longer exists.' is visible and UI responds.");
        TIO.Put_Line ("  FINISH: Cancel or close the FILE DIALOG after checking it. Either passes.");
        dialog_window := Dialog.create
          (parent            => state.parent,
           dialog_mode       => Dialog.Open_File,
           initial_directory =>
             Dialog.make_posix_path (UString.To_String (state.missing_dir)),
           completion        => on_completion'Unrestricted_Access,
           user_data         => State_Conversions.To_Address (state));

      when Repeated_Lifecycle =>
        TIO.Put_Line
          ("[6/6] Repeated lifecycle - cycle" &
           Natural'image (state.progress.repeat_count + 1) & "/" &
           Positive'image (REPEAT_TARGET) & ".");
        TIO.Put_Line ("  ACTION: Cancel or close the FILE DIALOG. Either is the required PASS path.");
        dialog_window := Dialog.create
          (parent            => state.parent,
           dialog_mode       => Dialog.Open_File,
           initial_directory =>
             Dialog.make_posix_path (UString.To_String (state.open_dir)),
           completion        => on_completion'Unrestricted_Access,
           user_data         => State_Conversions.To_Address (state));

      when Finished =>
        state.progress.mark_completed;
        require_ok
          (Clair.Event_Loop.quit (state.event_loop.all),
           "File Dialog acceptance Event Loop quit failed");
        return;
    end case;

    state.progress.set_active (dialog_window);
    print_scale (dialog_window);
  end launch_dialog;

  procedure on_action_clicked
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);
    state : constant State_Pointer := state_from_address (user_data);
  begin
    if state.progress.failed or else state.progress.aborted or else
       state.progress.completed
    then
      return;
    end if;
    launch_dialog (state);
  exception
    when error : others =>
      stop_with_failure
        (state, "stage launch failed: " & Ada.Exceptions.Exception_Message (error));
  end on_action_clicked;

  function on_parent_close
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma Unreferenced (sender, ev);
    state : constant State_Pointer := state_from_address (user_data);
  begin
    if not state.progress.completed and then not state.progress.failed then
      state.progress.mark_aborted;
      TIO.Put_Line
        (TIO.Standard_Error,
         "[ABORT] acceptance host Window closed before all stages completed");
    end if;

    declare
      ignored : constant Clair.Status.Code :=
        Clair.Event_Loop.quit (state.event_loop.all);
      pragma Unreferenced (ignored);
    begin
      null;
    end;
    return True;
  end on_parent_close;

  event_loop          : aliased Clair.Event_Loop.Context;
  event_source        : Guiyom.Session.Event_Source.Context;
  runtime_owner       : Guiyom.Default_Runtime.Owner;
  runtime             : Guiyom.Default_Runtime.Runtime_Access := null;
  session             : aliased Guiyom.Session.Context;
  parent              : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
  root                : Guiyom.Widget.Layout.Column.Column_Access := null;
  app                 : aliased App_State;
  event_loop_live     : Boolean := False;
  runtime_live        : Boolean := False;
  session_live        : Boolean := False;
  event_source_live   : Boolean := False;

  procedure cleanup is
    dialog : Guiyom.Widget.Window.Handle := app.progress.active;
  begin
    if not dialog.is_null then
      begin
        dialog.destroy;
      exception
        when others => null;
      end;
      app.progress.clear_active;
    end if;

    if event_source_live then
      begin
        require_ok (Guiyom.Session.Event_Source.unregister (event_source),
          "Session Event Source removal failed");
      exception
        when cleanup_error : others =>
          -- No downstream teardown or stack unwind with a retained source.
          begin
            TIO.Put_Line (TIO.Standard_Error,
              "SESSION_EVENT_SOURCE_CLEANUP_FAIL_STOP: " &
              Ada.Exceptions.Exception_Information (cleanup_error));
            TIO.Flush (TIO.Standard_Error);
          exception when others => null; end;
          GNAT.OS_Lib.OS_Exit (1);
      end;
      event_source_live := False;
    end if;

    if not parent.is_null then
      begin
        parent.destroy;
      exception
        when others => null;
      end;
    end if;

    if session_live then
      begin
        Guiyom.Session.finalize (session);
      exception
        when others => null;
      end;
      session_live := False;
    end if;

    if runtime_live then
      begin
        declare
          ignored : constant Clair.Status.Code :=
            Guiyom.Default_Runtime.finalize (runtime_owner);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      exception
        when others => null;
      end;
      runtime_live := False;
    end if;

    if event_loop_live then
      begin
        declare
          ignored : constant Clair.Status.Code :=
            Clair.Event_Loop.finalize (event_loop);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      exception
        when others => null;
      end;
      event_loop_live := False;
    end if;
  end cleanup;

begin
  TIO.Put_Line ("=== Guiyom native File Dialog acceptance ===");
  TIO.Put_Line ("Complete all six stages in order. Follow each ACTION/CHECK line.");
  TIO.Put_Line
    ("Stages 1-3: only the PASS action advances; Cancel/FILE DIALOG Close is RETRY only.");
  TIO.Put_Line
    ("Stages 4-6: Cancel or FILE DIALOG Close is the required PASS action.");
  TIO.Put_Line
    ("Closing the acceptance host Window aborts the run cleanly; it never counts as PASS.");
  TIO.Put_Line
    ("Run this fixture on each claimed desktop production path. Review fractional scale");
  TIO.Put_Line
    ("only when the compositor/session is actually configured for fractional scaling.");

  app.open_dir := env_path ("GUIYOM_FILE_DIALOG_ACCEPTANCE_OPEN_DIR");
  app.open_file := env_path ("GUIYOM_FILE_DIALOG_ACCEPTANCE_OPEN_FILE");
  app.deep_dir := env_path ("GUIYOM_FILE_DIALOG_ACCEPTANCE_DEEP_DIR");
  app.deep_parent := env_path ("GUIYOM_FILE_DIALOG_ACCEPTANCE_DEEP_PARENT");
  app.save_dir := env_path ("GUIYOM_FILE_DIALOG_ACCEPTANCE_SAVE_DIR");
  app.save_file := env_path ("GUIYOM_FILE_DIALOG_ACCEPTANCE_SAVE_FILE");
  app.missing_dir := env_path ("GUIYOM_FILE_DIALOG_ACCEPTANCE_MISSING_DIR");

  require_ok
    (Clair.Event_Loop.initialize (event_loop),
     "File Dialog acceptance Event Loop initialization failed");
  event_loop_live := True;

  require_ok
    (Guiyom.Default_Runtime.initialize (runtime_owner),
     "File Dialog acceptance Runtime initialization failed");
  runtime_live := True;
  runtime := Guiyom.Default_Runtime.get_runtime (runtime_owner);
  if runtime = null then
    raise Program_Error with
      "File Dialog acceptance Runtime owner returned null";
  end if;

  Guiyom.Session.initialize (session, runtime.all);
  session_live := True;

  app.event_loop := event_loop'Unchecked_Access;
  app.session := session'Unchecked_Access;

  parent := Guiyom.Widget.Window.create
              (context             => session'Unchecked_Access,
               initial_client_size =>
                 (width  => Guiyom.Extent(720),
                  height => Guiyom.Extent(220)),
               title               => "Guiyom File Dialog Acceptance");
  app.parent := parent;

  root := Guiyom.Widget.Layout.Column.create;
  root.set_spacing (10);
  root.set_padding ((left => 14, top => 14, right => 14, bottom => 14));
  root.set_visible (True);
  parent.add_child (Guiyom.Widget.Widget_Access (root));

  app.instruction := Guiyom.Widget.Label.create ("");
  app.instruction.set_hit_test_enabled (False);
  root.add_child (Guiyom.Widget.Widget_Access (app.instruction));

  app.status := Guiyom.Widget.Label.create ("");
  app.status.set_hit_test_enabled (False);
  root.add_child (Guiyom.Widget.Widget_Access (app.status));

  app.action := Guiyom.Widget.Button.create ("Open Stage 1");
  app.action.set_click_handler
    (on_action_clicked'Unrestricted_Access,
     app'Address);
  root.add_child (Guiyom.Widget.Widget_Access (app.action));

  parent.add_listener
    (Guiyom.Events.Window_Close,
     on_parent_close'Unrestricted_Access,
     app'Address);
  parent.request_widget_focus (Guiyom.Widget.Widget_Access (app.action));
  show_ready_for_stage (state_from_address (app'Address));
  parent.set_visible (True);

  event_source_live := True; -- Cleanup obligation includes failed registration.
  require_ok
    (Guiyom.Session.Event_Source.register
       (self       => event_source,
        event_loop => event_loop'Unchecked_Access,
        session    => session'Unchecked_Access),
     "File Dialog acceptance Session Event Source registration failed");

  require_ok
    (Clair.Event_Loop.run (event_loop),
     "File Dialog acceptance Event Loop failed");

  if app.progress.failed then
    cleanup;
    TIO.Put_Line
      (TIO.Standard_Error,
       "Result: [FAILURE] File Dialog acceptance stage failed.");
    Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
    return;
  elsif app.progress.aborted then
    cleanup;
    TIO.Put_Line
      (TIO.Standard_Error,
       "Result: [ABORTED] File Dialog acceptance host was closed by the operator.");
    Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
    return;
  elsif not app.progress.completed then
    raise Program_Error with "File Dialog acceptance stopped before completion";
  end if;

  declare
    diagnostics : constant Guiyom.Diagnostics.Snapshot :=
      session.get_diagnostics_snapshot;
  begin
    if diagnostics.display_backend_crash_count /= 0 or else
       diagnostics.display_callback_failure_count /= 0
    then
      raise Program_Error with
        "File Dialog acceptance observed unexpected Display diagnostics";
    end if;
  end;

  cleanup;
  TIO.Put_Line ("Result: [SUCCESS] Guiyom native File Dialog acceptance passed.");
exception
  when error : others =>
    begin
      TIO.Put_Line
        (TIO.Standard_Error,
       "Result: [FAILURE] " & Ada.Exceptions.Exception_Information (error));
    exception when others => null; end;
    cleanup;
    Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end Guiyom_File_Dialog_Acceptance;

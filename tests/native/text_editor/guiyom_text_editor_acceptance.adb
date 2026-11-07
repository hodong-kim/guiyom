-- ============================================================================
-- guiyom_text_editor_acceptance.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with GNAT.OS_Lib;
with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Clair.Event_Loop;
with Clair.Status;
with Clair.Unicode.UTF8;
with Guiyom;
with Guiyom.Default_Runtime;
with Guiyom.Diagnostics;
with Guiyom.Events;
with Guiyom.Session;
with Guiyom.Session.Event_Source;
with Guiyom.Text_Document;
with Guiyom.Text_Document.Tester;
with Guiyom.Text_Input;
with Guiyom.Text_Layout;
with Guiyom.Widget;
with Guiyom.Widget.Button;
with Guiyom.Widget.Label;
with Guiyom.Widget.Layout.Column;
with Guiyom.Widget.Text_Editor;
with Guiyom.Widget.Text_Editor.Tester;
with Guiyom.Widget.Window;
with Interfaces;
with System;
with System.Address_To_Access_Conversions;

procedure Guiyom_Text_Editor_Acceptance is

  package TIO renames Ada.Text_IO;
  package UString renames Ada.Strings.Unbounded;
  package Document renames Guiyom.Text_Document;
  package Document_Tester renames Guiyom.Text_Document.Tester;
  package TE renames Guiyom.Widget.Text_Editor;
  package TE_Tester renames Guiyom.Widget.Text_Editor.Tester;

  use type Clair.Status.Code;
  use type Document.Revision;
  use type Document.Status;
  use type Guiyom.Coord;
  use type Guiyom.Default_Runtime.Runtime_Access;
  use type Guiyom.Diagnostics.Counter;
  use type Guiyom.Text_Input.Status;
  use type Guiyom.Widget.Button.Button_Access;
  use type Guiyom.Widget.Label.Label_Access;
  use type TE.Text_Editor_Access;
  use type TE.Viewport_Status;

  SOURCE_TEXT : constant String :=
    "alpha beta gamma" & Character'Val (10) &
    "second line: click after this text" & Character'Val (10) &
    "third line remains visible";

  acceptance_hold        : Document.Hold;
  acceptance_hold_active : Boolean := False;

  type Stage_Kind is
    (Needs_Prepare,
     Needs_Native_Click,
     Needs_Caret_Visual_Verify,
     Needs_IME_Preedit_Verify,
     Needs_IME_Commit_Verify,
     Finished);

  type Event_Loop_Access is access all Clair.Event_Loop.Context;

  type App_State is record
    event_loop          : Event_Loop_Access := null;
    stage               : Stage_Kind := Needs_Prepare;
    editor              : TE.Text_Editor_Access := null;
    instruction         : Guiyom.Widget.Label.Label_Access := null;
    status              : Guiyom.Widget.Label.Label_Access := null;
    prepare             : Guiyom.Widget.Button.Button_Access := null;
    resume_worker       : Guiyom.Widget.Button.Button_Access := null;
    verify_caret        : Guiyom.Widget.Button.Button_Access := null;
    verify_preedit      : Guiyom.Widget.Button.Button_Access := null;
    verify_commit       : Guiyom.Widget.Button.Button_Access := null;
    preedit_text        : UString.Unbounded_String;
    preedit_start       : Guiyom.Text_Input.Offset := 0;
    preedit_end         : Guiyom.Text_Input.Offset := 0;
    preedit_revision    : Document.Revision := Document.NO_REVISION;
    responsive_observed : Boolean := False;
    completed           : Boolean := False;
    aborted             : Boolean := False;
    failed              : Boolean := False;
  end record;

  package State_Conversions is new System.Address_To_Access_Conversions (App_State);
  subtype State_Pointer is State_Conversions.Object_Pointer;
  use type State_Pointer;

  function has_multibyte_utf8 (text : String) return Boolean is
  begin
    for value of text loop
      if Character'Pos (value) >= 16#80# then
        return True;
      end if;
    end loop;
    return False;
  end has_multibyte_utf8;

  function state_from_address (value : System.Address) return State_Pointer is
    state : constant State_Pointer := State_Conversions.To_Pointer (value);
  begin
    if state = null then
      raise Program_Error with "Text Editor acceptance callback state is null";
    end if;
    return state;
  end state_from_address;

  procedure quit_loop (state : State_Pointer) is
  begin
    if state.event_loop /= null then
      declare
        ignored : constant Clair.Status.Code :=
          Clair.Event_Loop.quit (state.event_loop.all);
        pragma Unreferenced (ignored);
      begin
        null;
      end;
    end if;
  end quit_loop;

  procedure stop_with_failure
    (state   : State_Pointer;
     message : String) is
  begin
    state.failed := True;
    TIO.Put_Line (TIO.Standard_Error, "[FAIL] " & message);
    if state.status /= null then
      begin
        state.status.set_text ("FAIL: " & message);
      exception
        when others => null;
      end;
    end if;
    quit_loop (state);
  end stop_with_failure;

  procedure on_prepare
    (sender    : access Guiyom.Widget.Button.Object'Class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);
    state  : constant State_Pointer := state_from_address (user_data);
    result : TE.Viewport_Status;
  begin
    if state.stage /= Needs_Prepare or else state.editor = null then
      return;
    end if;

    state.editor.set_viewport_anchor (0, 0, result);
    if result = TE.Not_Ready then
      state.status.set_text
        ("Editor is not ready yet. Click Prepare Editor again.");
      return;
    elsif result /= TE.Presented then
      stop_with_failure
        (state, "initial viewport publication failed: " & result'Image);
      return;
    end if;

    TE_Tester.pause_next_caret_staging_for_test (state.editor.all);
    state.stage := Needs_Native_Click;
    state.prepare.set_enabled (False);
    state.resume_worker.set_enabled (True);
    state.instruction.set_text
      ("Stage 2: click inside the SECOND text line, then click Resume Caret Worker.");
    state.status.set_text
      ("Caret work will pause on a Session worker; Resume must still react immediately without stealing editor focus.");
    TIO.Put_Line
      ("[READY] viewport presented; next native Text_Editor caret worker will pause");
  exception
    when failure : others =>
      stop_with_failure
        (state, "Prepare raised: " & Ada.Exceptions.Exception_Information (failure));
  end on_prepare;

  procedure on_resume_worker
    (sender    : access Guiyom.Widget.Button.Object'Class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);
    state : constant State_Pointer := state_from_address (user_data);
  begin
    if state.stage /= Needs_Native_Click or else state.editor = null then
      return;
    end if;

    if not TE_Tester.wait_for_caret_staging_pause_for_test
      (state.editor.all, timeout_secs => 0.0)
    then
      state.status.set_text
        ("No paused caret worker yet. Click inside Text Editor first, then click Resume again.");
      return;
    end if;

    state.responsive_observed := True;
    TE_Tester.resume_caret_staging_for_test (state.editor.all);
    state.stage := Needs_Caret_Visual_Verify;
    state.resume_worker.set_enabled (False);
    state.verify_caret.set_enabled (True);
    state.instruction.set_text
      ("Stage 3: wait for the caret to appear, then click I See The Caret - Verify.");
    state.status.set_text
      ("PASS so far: native click reached paused worker-side caret work while UI dispatch remained responsive.");
    TIO.Put_Line
      ("[PASS] native pointer admission reached paused Session work; UI dispatch remained responsive");
  exception
    when failure : others =>
      stop_with_failure
        (state, "Resume raised: " & Ada.Exceptions.Exception_Information (failure));
  end on_resume_worker;

  procedure on_verify_caret
    (sender    : access Guiyom.Widget.Button.Object'Class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);
    state : constant State_Pointer := state_from_address (user_data);
    request_generation   : Interfaces.Unsigned_64;
    published_generation : Interfaces.Unsigned_64;
    valid                : Boolean;
    position             : Document.Offset;
    affinity             : Guiyom.Text_Layout.Text_Affinity;
    caret_x              : Guiyom.Coord;
    caret_y              : Guiyom.Coord;
    caret_height         : Guiyom.Extent;
    document_revision    : Document.Revision;
  begin
    if state.stage /= Needs_Caret_Visual_Verify or else state.editor = null then
      return;
    end if;

    TE_Tester.caret_for_test
      (state.editor.all,
       request_generation,
       published_generation,
       valid,
       position,
       affinity,
       caret_x,
       caret_y,
       caret_height,
       document_revision);

    if not state.responsive_observed then
      stop_with_failure (state, "responsive-dispatch stage was not observed");
      return;
    elsif not state.editor.is_focused then
      state.status.set_text
        ("Text Editor lost focus. Restart the fixture and keep Resume/Verify non-focusable controls only.");
      return;
    elsif not valid or else request_generation = 0 or else
          published_generation /= request_generation or else
          caret_height = 0 or else document_revision = Document.NO_REVISION
    then
      state.status.set_text
        ("Caret is not published yet. Wait briefly, then click Verify again.");
      return;
    end if;

    if not TE_Tester.cim_provider_focused_for_test (state.editor.all) then
      state.status.set_text
        ("Caret is visible, but Cim provider focus has not projected yet. " &
         "Click Verify again after a brief wait.");
      return;
    end if;

    state.stage := Needs_IME_Preedit_Verify;
    state.verify_caret.set_enabled (False);
    state.verify_preedit.set_enabled (True);
    state.instruction.set_text
      ("Stage 4: keep desktop layout English. Press Shift+Space (or Hangul), " &
       "type r k s, DO NOT press Space, confirm visible Korean preedit, then " &
       "click I See Korean Preedit - Verify.");
    state.status.set_text
      ("PASS: native click/caret and Window-to-Cim provider focus are live. " &
       "The next stage requires a real keyboard composition.");
    TIO.Put_Line
      ("[PASS] operator confirmed visible caret and exact Cim provider focus; " &
       "snapshot position=" & Document.Offset'Image (position) &
       " x=" & Guiyom.Coord'Image (caret_x) &
       " y=" & Guiyom.Coord'Image (caret_y) &
       " affinity=" & Guiyom.Text_Layout.Text_Affinity'Image (affinity));
  exception
    when failure : others =>
      stop_with_failure
        (state, "Verify raised: " & Ada.Exceptions.Exception_Information (failure));
  end on_verify_caret;

  procedure on_verify_preedit
    (sender    : access Guiyom.Widget.Button.Object'Class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);
    state : constant State_Pointer := state_from_address (user_data);
    snapshot : Guiyom.Text_Input.Snapshot;
    input_status : Guiyom.Text_Input.Status;
    data : UString.Unbounded_String;
    next_offset : Document.Offset := 0;
    captured_revision : Document.Revision := Document.NO_REVISION;
    complete : Boolean := False;
    doc_status : Document.Status;
  begin
    if state.stage /= Needs_IME_Preedit_Verify or else state.editor = null then
      return;
    end if;

    if not state.editor.is_focused or else
       not TE_Tester.cim_provider_focused_for_test (state.editor.all)
    then
      state.status.set_text
        ("Text Editor/provider focus was lost. Restart the fixture before " &
         "claiming physical IME acceptance.");
      return;
    end if;

    TE_Tester.capture_text_snapshot_for_test
      (state.editor.all, snapshot, input_status);
    if input_status /= Guiyom.Text_Input.Applied or else
       not snapshot.composition.active or else
       UString.Length (snapshot.composition.text) < 3
    then
      state.status.set_text
        ("No active multibyte composition yet. Keep the editor focused, " &
         "toggle Hangul, type r k s, then verify again.");
      return;
    elsif Clair.Unicode.UTF8.validate
            (UString.To_String (snapshot.composition.text)) /= Clair.Status.OK
    then
      stop_with_failure (state, "visible preedit is not valid UTF-8");
      return;
    elsif not has_multibyte_utf8
                (UString.To_String (snapshot.composition.text))
    then
      state.status.set_text
        ("Composition is active but is not multibyte Korean text. " &
         "Toggle Hangul and type r k s before verifying.");
      return;
    elsif snapshot.composition.replacement_range.start_offset >
            snapshot.composition.replacement_range.end_offset or else
          snapshot.composition.replacement_range.end_offset >
            Guiyom.Text_Input.Offset (SOURCE_TEXT'Length)
    then
      stop_with_failure
        (state, "preedit replacement range escaped the original document");
      return;
    end if;

    Document.read
      (acceptance_hold,
       0,
       Document.Offset (SOURCE_TEXT'Length),
       data,
       next_offset,
       captured_revision,
       complete,
       doc_status);
    if doc_status /= Document.Success or else
       not complete or else
       next_offset /= Document.Offset (SOURCE_TEXT'Length) or else
       UString.To_String (data) /= SOURCE_TEXT
    then
      stop_with_failure
        (state, "preedit mutated committed document before physical commit");
      return;
    end if;

    state.preedit_text := snapshot.composition.text;
    state.preedit_start := snapshot.composition.replacement_range.start_offset;
    state.preedit_end := snapshot.composition.replacement_range.end_offset;
    state.preedit_revision := captured_revision;
    state.stage := Needs_IME_Commit_Verify;
    state.verify_preedit.set_enabled (False);
    state.verify_commit.set_enabled (True);
    state.instruction.set_text
      ("Stage 5: press Space ONCE while the editor remains focused. " &
       "Confirm the Korean preedit commits and a single space follows it, " &
       "then click Korean Commit - Verify.");
    state.status.set_text
      ("PASS: operator saw preedit and Text_Editor reports matching active " &
       "multibyte composition without committed-document mutation.");
    TIO.Put_Line
      ("[PASS] operator confirmed visible Korean preedit; bytes=" &
       Natural'Image (UString.Length (state.preedit_text)) &
       " replace=[" & Guiyom.Text_Input.Offset'Image (state.preedit_start) &
       "," & Guiyom.Text_Input.Offset'Image (state.preedit_end) & ")");
  exception
    when failure : others =>
      stop_with_failure
        (state, "Preedit verify raised: " &
         Ada.Exceptions.Exception_Information (failure));
  end on_verify_preedit;

  procedure on_verify_commit
    (sender    : access Guiyom.Widget.Button.Object'Class;
     user_data : System.Address)
  is
    pragma Unreferenced (sender);
    state : constant State_Pointer := state_from_address (user_data);
    snapshot : Guiyom.Text_Input.Snapshot;
    input_status : Guiyom.Text_Input.Status;
    expected : UString.Unbounded_String;
    data : UString.Unbounded_String;
    next_offset : Document.Offset := 0;
    captured_revision : Document.Revision := Document.NO_REVISION;
    complete : Boolean := False;
    start_index : Natural;
    end_index : Natural;
    expected_caret : Guiyom.Text_Input.Offset;
    extent : Document.Offset;
    doc_status : Document.Status;
  begin
    if state.stage /= Needs_IME_Commit_Verify or else state.editor = null then
      return;
    end if;

    if not state.editor.is_focused or else
       not TE_Tester.cim_provider_focused_for_test (state.editor.all)
    then
      state.status.set_text
        ("Text Editor/provider focus was lost before commit verification.");
      return;
    end if;

    TE_Tester.capture_text_snapshot_for_test
      (state.editor.all, snapshot, input_status);
    if input_status /= Guiyom.Text_Input.Applied then
      state.status.set_text
        ("Post-commit input snapshot is not ready yet. Verify again shortly.");
      return;
    elsif snapshot.composition.active then
      state.status.set_text
        ("Composition is still active. Press Space once, then verify again.");
      return;
    end if;

    start_index := Natural (state.preedit_start);
    end_index := Natural (state.preedit_end);
    if start_index > SOURCE_TEXT'Length or else end_index > SOURCE_TEXT'Length then
      stop_with_failure (state, "captured preedit range is no longer representable");
      return;
    end if;

    if start_index > 0 then
      UString.Append
        (expected,
         SOURCE_TEXT
           (SOURCE_TEXT'First ..
            SOURCE_TEXT'First + start_index - 1));
    end if;
    UString.Append (expected, state.preedit_text);
    UString.Append (expected, " ");
    if end_index < SOURCE_TEXT'Length then
      UString.Append
        (expected,
         SOURCE_TEXT
           (SOURCE_TEXT'First + end_index .. SOURCE_TEXT'Last));
    end if;

    extent := Document.extent (acceptance_hold);
    if extent /= Document.Offset (UString.Length (expected)) then
      stop_with_failure
        (state, "physical IME commit produced unexpected document extent");
      return;
    end if;

    Document.read
      (acceptance_hold,
       0,
       extent,
       data,
       next_offset,
       captured_revision,
       complete,
       doc_status);
    expected_caret :=
      state.preedit_start +
      Guiyom.Text_Input.Offset (UString.Length (state.preedit_text) + 1);
    if doc_status /= Document.Success or else
       not complete or else
       next_offset /= extent or else
       UString.To_String (data) /= UString.To_String (expected)
    then
      stop_with_failure
        (state, "physical preedit commit/Space fallback was not exactly-once");
      return;
    elsif captured_revision = state.preedit_revision or else
          snapshot.document_extent /= Guiyom.Text_Input.Offset (extent) or else
          snapshot.selection.anchor_offset /= expected_caret or else
          snapshot.selection.focus_offset /= expected_caret or else
          TE_Tester.input_document_revision_for_test (state.editor.all) /=
            captured_revision
    then
      stop_with_failure
        (state, "post-IME selection/document revision authority is inconsistent");
      return;
    end if;

    state.stage := Finished;
    state.completed := True;
    state.verify_commit.set_enabled (False);
    state.status.set_text
      ("PASS: physical key delivery, visible Korean preedit, V3 commit and " &
       "exactly-one Space fallback all verified.");
    TIO.Put_Line
      ("[PASS] physical Korean composition committed exactly once; caret=" &
       Guiyom.Text_Input.Offset'Image (expected_caret) &
       " revision=" & Document.Revision'Image (captured_revision));
    quit_loop (state);
  exception
    when failure : others =>
      stop_with_failure
        (state, "Commit verify raised: " &
         Ada.Exceptions.Exception_Information (failure));
  end on_verify_commit;

  function on_parent_close
    (sender    : access Guiyom.Widget.Object'Class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma Unreferenced (sender, ev);
    state : constant State_Pointer := state_from_address (user_data);
  begin
    if not state.completed and then not state.failed then
      state.aborted := True;
      TIO.Put_Line
        (TIO.Standard_Error,
         "[ABORT] Text Editor acceptance Window closed before verification");
    end if;
    quit_loop (state);
    return True;
  end on_parent_close;

  procedure require_ok
    (result  : Clair.Status.Code;
     message : String) is
  begin
    if result /= Clair.Status.OK then
      raise Program_Error with message & ": " & result'Image;
    end if;
  end require_ok;

  event_loop        : aliased Clair.Event_Loop.Context;
  event_source      : Guiyom.Session.Event_Source.Context;
  runtime_owner     : Guiyom.Default_Runtime.Owner;
  runtime           : Guiyom.Default_Runtime.Runtime_Access := null;
  session           : aliased Guiyom.Session.Context;
  parent            : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
  root              : Guiyom.Widget.Layout.Column.Column_Access := null;
  document_ctx      : Document.Context;
  document_open     : Boolean := False;
  app               : aliased App_State;
  event_loop_live   : Boolean := False;
  runtime_live      : Boolean := False;
  session_live      : Boolean := False;
  event_source_live : Boolean := False;

  procedure cleanup is
  begin
    if app.editor /= null then
      begin
        TE_Tester.resume_caret_staging_for_test (app.editor.all);
      exception
        when others => null;
      end;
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
    app.editor := null;

    if acceptance_hold_active then
      begin
        Document.release (acceptance_hold);
      exception
        when others => null;
      end;
      acceptance_hold_active := False;
    end if;

    if document_open then
      begin
        Document.close (document_ctx);
      exception
        when others => null;
      end;
      document_open := False;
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
  TIO.Put_Line ("=== Guiyom native Text Editor acceptance ===");
  TIO.Put_Line ("1. Click Prepare Editor after the Window appears.");
  TIO.Put_Line ("2. Click inside the second Text Editor line, away from its left edge.");
  TIO.Put_Line ("3. Click Resume Caret Worker while caret work is intentionally paused.");
  TIO.Put_Line ("4. Confirm the caret is visible; click I See The Caret - Verify.");
  TIO.Put_Line ("5. Keep desktop layout English. Press Shift+Space (or Hangul), type r k s.");
  TIO.Put_Line ("6. While Korean preedit is visible, click I See Korean Preedit - Verify.");
  TIO.Put_Line ("7. Press Space once; confirm commit plus one following space.");
  TIO.Put_Line ("8. Click Korean Commit - Verify. Closing early is an abort.");

  require_ok
    (Clair.Event_Loop.initialize (event_loop),
     "Text Editor acceptance Event Loop initialization failed");
  event_loop_live := True;

  require_ok
    (Guiyom.Default_Runtime.initialize (runtime_owner),
     "Text Editor acceptance Runtime initialization failed");
  runtime_live := True;
  runtime := Guiyom.Default_Runtime.get_runtime (runtime_owner);
  if runtime = null then
    raise Program_Error with
      "Text Editor acceptance Runtime owner returned null";
  end if;

  Guiyom.Session.initialize (session, runtime.all);
  session_live := True;

  declare
    result : Document.Status;
  begin
    Document_Tester.open_synthetic
      (document_ctx,
       Document.Offset (SOURCE_TEXT'Length),
       SOURCE_TEXT,
       False,
       result);
    if result /= Document.Success then
      raise Program_Error with
        "Text Editor acceptance synthetic document open failed: " & result'Image;
    end if;
  end;
  document_open := True;

  declare
    result : Document.Status;
  begin
    Document.acquire_hold (document_ctx, acceptance_hold, result);
    if result /= Document.Success then
      raise Program_Error with
        "Text Editor acceptance document hold failed: " & result'Image;
    end if;
  end;
  acceptance_hold_active := True;

  app.event_loop := event_loop'Unchecked_Access;
  app.editor := TE.create (document_ctx);

  parent := Guiyom.Widget.Window.create
              (context             => session'Unchecked_Access,
               initial_client_size =>
                 (width  => Guiyom.Extent(820),
                  height => Guiyom.Extent(560)),
               title               => "Guiyom Text Editor X11 Acceptance");

  root := Guiyom.Widget.Layout.Column.create;
  root.set_spacing (10);
  root.set_padding ((left => 14, top => 14, right => 14, bottom => 14));
  root.set_visible (True);
  parent.add_child (Guiyom.Widget.Widget_Access (root));

  app.instruction := Guiyom.Widget.Label.create
    ("Stage 1: click Prepare Editor. The editor below will become the native pointer target.");
  app.instruction.set_hit_test_enabled (False);
  root.add_child (Guiyom.Widget.Widget_Access (app.instruction));

  app.status := Guiyom.Widget.Label.create
    ("Waiting for the initial bounded viewport publication.");
  app.status.set_hit_test_enabled (False);
  root.add_child (Guiyom.Widget.Widget_Access (app.status));

  root.add_child (Guiyom.Widget.Widget_Access (app.editor));
  root.set_child_grow_weight (Guiyom.Widget.Widget_Access (app.editor), 1);

  app.prepare := Guiyom.Widget.Button.create ("Prepare Editor");
  app.prepare.set_click_handler
    (on_prepare'Unrestricted_Access, app'Address);
  root.add_child (Guiyom.Widget.Widget_Access (app.prepare));

  app.resume_worker := Guiyom.Widget.Button.create ("Resume Caret Worker");
  app.resume_worker.set_focusable (False);
  app.resume_worker.set_enabled (False);
  app.resume_worker.set_click_handler
    (on_resume_worker'Unrestricted_Access, app'Address);
  root.add_child (Guiyom.Widget.Widget_Access (app.resume_worker));

  app.verify_caret := Guiyom.Widget.Button.create ("I See The Caret - Verify");
  app.verify_caret.set_focusable (False);
  app.verify_caret.set_enabled (False);
  app.verify_caret.set_click_handler
    (on_verify_caret'Unrestricted_Access, app'Address);
  root.add_child (Guiyom.Widget.Widget_Access (app.verify_caret));

  app.verify_preedit :=
    Guiyom.Widget.Button.create ("I See Korean Preedit - Verify");
  app.verify_preedit.set_focusable (False);
  app.verify_preedit.set_enabled (False);
  app.verify_preedit.set_click_handler
    (on_verify_preedit'Unrestricted_Access, app'Address);
  root.add_child (Guiyom.Widget.Widget_Access (app.verify_preedit));

  app.verify_commit := Guiyom.Widget.Button.create ("Korean Commit - Verify");
  app.verify_commit.set_focusable (False);
  app.verify_commit.set_enabled (False);
  app.verify_commit.set_click_handler
    (on_verify_commit'Unrestricted_Access, app'Address);
  root.add_child (Guiyom.Widget.Widget_Access (app.verify_commit));

  parent.add_listener
    (Guiyom.Events.Window_Close,
     on_parent_close'Unrestricted_Access,
     app'Address);
  parent.request_widget_focus (Guiyom.Widget.Widget_Access (app.prepare));
  parent.set_visible (True);

  event_source_live := True; -- Cleanup obligation includes failed registration.
  require_ok
    (Guiyom.Session.Event_Source.register
       (self       => event_source,
        event_loop => event_loop'Unchecked_Access,
        session    => session'Unchecked_Access),
     "Text Editor acceptance Session Event Source registration failed");

  require_ok
    (Clair.Event_Loop.run (event_loop),
     "Text Editor acceptance Event Loop failed");

  if app.failed then
    cleanup;
    TIO.Put_Line
      (TIO.Standard_Error,
       "Result: [FAILURE] Text Editor native acceptance failed.");
    Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
    return;
  elsif app.aborted then
    cleanup;
    TIO.Put_Line
      (TIO.Standard_Error,
       "Result: [ABORTED] Text Editor native acceptance was closed early.");
    Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
    return;
  elsif not app.completed then
    raise Program_Error with
      "Text Editor acceptance stopped before completion";
  end if;

  declare
    diagnostics : constant Guiyom.Diagnostics.Snapshot :=
      session.get_diagnostics_snapshot;
  begin
    if diagnostics.display_backend_crash_count /= 0 or else
       diagnostics.display_callback_failure_count /= 0
    then
      raise Program_Error with
        "Text Editor acceptance observed unexpected Display diagnostics";
    end if;
  end;

  cleanup;
  TIO.Put_Line
    ("Result: [SUCCESS] native Text Editor pointer/focus/caret and physical " &
     "Korean IME acceptance passed.");
exception
  when failure : others =>
    begin
      TIO.Put_Line
        (TIO.Standard_Error,
       "Result: [FAILURE] " & Ada.Exceptions.Exception_Information (failure));
    exception when others => null; end;
    cleanup;
    Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end Guiyom_Text_Editor_Acceptance;

-- ============================================================================
-- guiyom_text_editor_ime_probe.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Clair.Status;
with Clair.Unicode.UTF8;
with Guiyom.Events;
with Guiyom.Text_Document;
with Guiyom.Text_Document.Tester;
with Guiyom.Text_Input;
with Guiyom.Widget;
with Guiyom.Widget.Text_Editor;
with Guiyom.Widget.Text_Editor.Tester;

procedure Guiyom_Text_Editor_IME_Probe is

  package TIO renames Ada.Text_IO;
  package UString renames Ada.Strings.Unbounded;
  package Document renames Guiyom.Text_Document;
  package Document_Tester renames Guiyom.Text_Document.Tester;
  package TE renames Guiyom.Widget.Text_Editor;
  package TE_Tester renames Guiyom.Widget.Text_Editor.Tester;

  use type Clair.Status.Code;
  use type Document.Revision;
  use type Document.Status;
  use type Guiyom.Text_Input.Status;
  use type TE.Text_Editor_Access;

  context         : Document.Context;
  hold            : Document.Hold;
  editor          : TE.Text_Editor_Access := null;
  document_open   : Boolean := False;
  hold_active     : Boolean := False;
  document_status : Document.Status;

  procedure cleanup is
    widget : Guiyom.Widget.Widget_Access := null;
  begin
    if editor /= null then
      begin
        editor.on_focus_out (null);
      exception
        when others => null;
      end;
      widget := Guiyom.Widget.Widget_Access (editor);
      begin
        Guiyom.Widget.destroy (widget);
      exception
        when others => null;
      end;
      editor := null;
    end if;

    if hold_active then
      begin
        Document.release (hold);
      exception
        when others => null;
      end;
      hold_active := False;
    end if;

    if document_open then
      begin
        Document.close (context);
      exception
        when others => null;
      end;
      document_open := False;
    end if;
  end cleanup;

  procedure fail (message : String) is
  begin
    raise Program_Error with message;
  end fail;

  procedure send_key
    (logical_value : Guiyom.Events.Input_Model_Value;
     source_value  : Guiyom.Events.Input_Model_Value;
     standard      : Guiyom.Events.Standard_Key :=
       Guiyom.Events.No_Standard_Key)
  is
    event : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Key_Press,
       source => Guiyom.Events.Native_Input,
       key    =>
         (source_key =>
            (model_id => Guiyom.Events.X11_SOURCE_KEY_MODEL_V1,
             value    => source_value),
          logical_key =>
            (standard => standard,
             model_id => Guiyom.Events.XKB_LOGICAL_KEY_MODEL_V1,
             value    => logical_value,
             coverage => Guiyom.Events.Complete),
          modifiers =>
            (standard_known  => Guiyom.Events.STANDARD_MOD_ALL,
             standard_active => 0,
             model_id        => Guiyom.Events.X11_CORE_MODIFIER_MODEL_V1,
             model_known     => 16#FF#,
             model_active    => 0,
             model_coverage  => Guiyom.Events.Complete,
             state_position  => Guiyom.Events.Before_Transition)),
       others => <>);
  begin
    editor.on_key_press (event'Access);
  end send_key;

  procedure capture
    (snapshot : out Guiyom.Text_Input.Snapshot;
     message  : String)
  is
    status : Guiyom.Text_Input.Status;
  begin
    TE_Tester.capture_text_snapshot_for_test
      (editor.all, snapshot, status);
    if status /= Guiyom.Text_Input.Applied then
      fail (message & ": " & status'Image);
    end if;
  end capture;

  snapshot         : Guiyom.Text_Input.Snapshot;
  preedit_text     : UString.Unbounded_String;
  committed        : UString.Unbounded_String;
  next_offset      : Document.Offset := 0;
  captured_revision : Document.Revision := Document.NO_REVISION;
  initial_revision : Document.Revision := Document.NO_REVISION;
  complete         : Boolean := False;

begin
  TIO.Put_Line ("=== Guiyom Text Editor Cim IME probe ===");

  Document_Tester.open_synthetic
    (context, 1, "x", False, document_status);
  if document_status /= Document.Success then
    fail ("IME probe document open failed: " & document_status'Image);
  end if;
  document_open := True;

  editor := TE.create (context);

  Document.acquire_hold (context, hold, document_status);
  if document_status /= Document.Success then
    fail ("IME probe document hold failed: " & document_status'Image);
  end if;
  hold_active := True;
  initial_revision := Document.current_revision (hold);

  -- Logical activation is enough for this deterministic canonical-key probe.
  -- The sample provider's focus-in hook is intentionally a no-op; physical
  -- Window focus remains covered by the operator native acceptance fixture.
  editor.on_focus_in (null);
  capture (snapshot, "focused Text_Editor snapshot unavailable");

  -- Match Cim's own V3 libhangul test observations exactly: X11 source key,
  -- XKB logical key and complete X11 core modifier facts.
  send_key (16#FF31#, 0);  -- Hangul toggle
  send_key (Character'Pos ('r'), 27);
  capture (snapshot, "preedit after r unavailable");
  if not snapshot.composition.active or else
     UString.Length (snapshot.composition.text) = 0
  then
    fail ("libhangul did not publish composition after r");
  end if;

  send_key (Character'Pos ('k'), 45);
  send_key (Character'Pos ('s'), 39);
  capture (snapshot, "preedit after r/k/s unavailable");
  if not snapshot.composition.active or else
     UString.Length (snapshot.composition.text) < 3 or else
     Clair.Unicode.UTF8.validate
       (UString.To_String (snapshot.composition.text)) /= Clair.Status.OK
  then
    fail ("libhangul did not publish valid multibyte composition");
  end if;
  preedit_text := snapshot.composition.text;

  if Document.current_revision (hold) /= initial_revision then
    fail ("preedit mutated committed document before commit");
  end if;

  -- libhangul commits the composition while allowing Space to continue. Guiyom
  -- must then insert that one unconsumed printable key exactly once.
  send_key
    (Character'Pos (' '), 65, Guiyom.Events.Standard_Space);
  capture (snapshot, "post-commit snapshot unavailable");

  if snapshot.composition.active then
    fail ("composition remained active after Space commit");
  end if;

  declare
    expected : constant String := UString.To_String (preedit_text) & " x";
    caret_offset : constant Guiyom.Text_Input.Offset :=
      Guiyom.Text_Input.Offset (UString.Length (preedit_text) + 1);
    extent   : constant Document.Offset := Document.extent (hold);
  begin
    if extent /= Document.Offset (expected'Length) then
      fail
        ("committed document extent mismatch: expected" &
         Natural'Image (expected'Length) & " got" &
         Document.Offset'Image (extent));
    end if;

    Document.read
      (hold,
       0,
       extent,
       committed,
       next_offset,
       captured_revision,
       complete,
       document_status);
    if document_status /= Document.Success or else
       not complete or else
       next_offset /= extent or else
       UString.To_String (committed) /= expected
    then
      fail ("preedit commit/unconsumed Space was not exactly-once");
    end if;

    if snapshot.document_extent /= Guiyom.Text_Input.Offset (extent) or else
       snapshot.selection.anchor_offset /= caret_offset or else
       snapshot.selection.focus_offset /= caret_offset or else
       TE_Tester.input_document_revision_for_test (editor.all) /= captured_revision
    then
      fail ("post-IME selection/revision authority is inconsistent");
    end if;
  end;

  cleanup;
  TIO.Put_Line
    ("Result: [SUCCESS] current Cim sample drove Text_Editor preedit, commit, " &
     "and exactly-once Space fallback.");
exception
  when failure : others =>
    cleanup;
    TIO.Put_Line
      (TIO.Standard_Error,
       "Result: [FAILURE] " & Ada.Exceptions.Exception_Information (failure));
    Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end Guiyom_Text_Editor_IME_Probe;

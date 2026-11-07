-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- Semantic caret/composition baseline; no native IME or presentation claim.
with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Real_Time;
with Ada.Strings.Unbounded;
with Ada.Strings.Fixed;
with Ada.Text_IO;
with Guiyom;
with Guiyom.Events;
with Guiyom.Render_Commands;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Session.Tester;
with Guiyom.Text_Document;
with Guiyom.Text_Input;
with Guiyom.Text_Layout;
with Guiyom.Widget;
with Guiyom.Widget.Window;
with Guiyom.Widget.Text_Editor;
with Guiyom.Widget.Text_Editor.Tester;
with Interfaces;

procedure Cpu_Interaction_Probe is
   package Doc renames Guiyom.Text_Document;
   package TE renames Guiyom.Widget.Text_Editor;
   package TET renames Guiyom.Widget.Text_Editor.Tester;
   package TI renames Guiyom.Text_Input;
   package US renames Ada.Strings.Unbounded;
   package RC renames Guiyom.Render_Commands;
   use type Ada.Real_Time.Time;
   use type Doc.Status;
   use type TE.Viewport_Status;
   use type TI.Status;
   use type TI.Selection;
   use type TI.Text_Range;
   use type US.Unbounded_String;
   use type Interfaces.Unsigned_64;
   use type Guiyom.Widget.Widget_Access;
   use type Guiyom.Coord;
   use type RC.Action;
   Original : constant String := "Guiyom office ffi AV 한글 日本語 العربية 😀" & ASCII.LF;
   Warmup : constant := 16;
   Samples : constant := 64;
   Phases : constant := 10;
   type Series is array (1 .. Samples, 1 .. Phases) of Duration;
   Submit_Times, Settle_Times : Series;
   Session : aliased Guiyom.Session.Context;
   Session_Live : Boolean := False;
   Context : Doc.Context;
   Hold : Doc.Hold;
   Window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
   Editor : TE.Text_Editor_Access;
   Pending_Child : Guiyom.Widget.Widget_Access := null;
   Batch : RC.Batch;
   Cleanup_Attempted, Uncertain : Boolean := False;
   Expected_Document : Doc.Revision := Doc.INITIAL_REVISION;
   Expected_Text : US.Unbounded_String := US.To_Unbounded_String (Original);
   Original_Extent : Doc.Offset;
   Expected_Selection : TI.Selection := (0, 0);
   Expected_Composition : US.Unbounded_String;
   Expected_Active : Boolean := False;
   Transaction : TI.Transaction;
   Expected_Input : TI.Revision;
   Expected_Activation : TI.Activation_Epoch;
   Before_Viewport, Before_Caret : Interfaces.Unsigned_64 := 0;
   Peak_Paragraphs, Completed, Cancel_Geometry_Unavailable : Natural := 0;
   Peak_Bytes : Doc.Offset := 0;
   Started, Submitted, Settled : Ada.Real_Time.Time;
   Base_Caret_X, Short_Preedit_X : Guiyom.Coord := 0;

   procedure Check (Value : Boolean; Message : String) is
   begin if not Value then raise Program_Error with Message; end if; end Check;
   procedure Clear_Batch is
   begin
      Check (not Uncertain, "Ambiguous cleanup must not be retried");
      Uncertain := True; RC.clear (Batch); Uncertain := False;
   end Clear_Batch;
   procedure Cleanup is
   begin
      Check (not Cleanup_Attempted and then not Uncertain, "Cleanup cannot be retried");
      Cleanup_Attempted := True;
      Clear_Batch;
      if Pending_Child /= null then
         if Pending_Child.get_parent = null then
            Uncertain := True; Guiyom.Widget.destroy (Pending_Child); Uncertain := False;
         else Pending_Child := null; end if;
      end if;
      if not Window.is_null then
         Uncertain := True; Guiyom.Widget.Window.destroy (Window); Uncertain := False;
      end if;
      if Session_Live then
         Uncertain := True;
         Guiyom.Session.Reference_Runtime_Fixture.finalize (Session);
         Session_Live := False; Uncertain := False;
         Check (Guiyom.Session.is_closed (Session), "Session did not close");
      end if;
      if Doc.is_active (Hold) then
         Uncertain := True; Doc.release (Hold); Uncertain := False;
      end if;
      Uncertain := True; Doc.close (Context); Uncertain := False;
      Check (not Doc.is_active (Hold) and then not Doc.is_open (Context),
             "Document did not settle");
   end Cleanup;

   procedure Capture_Generations is
      Req, Pub : Interfaces.Unsigned_64;
      First, Bytes, Position : Doc.Offset;
      Residual, Height : Guiyom.Extent;
      Lines, Paragraphs : Natural;
      Revision : Doc.Revision;
      Valid : Boolean;
      Affinity : Guiyom.Text_Layout.Text_Affinity;
      X, Y : Guiyom.Coord;
   begin
      TET.snapshot_for_test (Editor.all, Req, Pub, First, Residual, Height,
                            Lines, Bytes, Revision, Paragraphs);
      Before_Viewport := Pub;
      TET.caret_for_test (Editor.all, Req, Pub, Valid, Position, Affinity, X, Y,
                          Height, Revision);
      Before_Caret := Req;
   end Capture_Generations;

   procedure Wait_Published (Phase : Natural) is
      Pending, Idle, Valid : Boolean;
      Admission : TE.Viewport_Status;
      Snapshot : TI.Snapshot;
      Status : TI.Status;
      Request, Published, Caret_Request, Caret_Published : Interfaces.Unsigned_64;
      First, Bytes, Position : Doc.Offset;
      Residual, Height, Caret_Height : Guiyom.Extent;
      Lines, Paragraphs : Natural;
      Revision, Caret_Revision : Doc.Revision;
      Affinity : Guiyom.Text_Layout.Text_Affinity;
      X, Y : Guiyom.Coord;
      Done, Observed : Boolean := False;
   begin
      for Attempt in 1 .. 5000 loop
         Guiyom.Session.Tester.process_event_queue_opportunity_for_test (Session);
         TET.pending_restage_for_test (Editor.all, Pending, Admission);
         Check (Admission not in TE.Closed | TE.Invalid_Range | TE.Invalid_UTF8 |
           TE.Resource_Limited | TE.Io_Failure | TE.Unsupported | TE.Stale |
           TE.Limit_Exceeded, "Terminal restage result");
         Check (not Guiyom.Session.Tester.blocking_failure_pending_for_test (Session),
                "Blocking work failed");
         Idle := Guiyom.Session.Tester.blocking_work_is_idle_for_test (Session);
         if not Pending and then Idle then
            TET.capture_text_snapshot_for_test (Editor.all, Snapshot, Status);
            TET.snapshot_for_test (Editor.all, Request, Published, First, Residual,
                                  Height, Lines, Bytes, Revision, Paragraphs);
            Observed := True;
            Done := Status = TI.Applied and then Snapshot.selection = Expected_Selection
              and then Snapshot.composition.active = Expected_Active
              and then Snapshot.composition.text = Expected_Composition
              and then Request = Published and then Revision = Expected_Document
              and then TET.projection_active_for_test (Editor.all) = Expected_Active;
            if Expected_Active then
               Done := Done and then Snapshot.composition.replacement_range = (0, 0)
                 and then Snapshot.composition.selection =
                   (TI.Offset (US.Length (Expected_Composition)), TI.Offset (US.Length (Expected_Composition)))
                 and then Snapshot.caret.available and then Snapshot.caret.rectangle.width > 0
                 and then Snapshot.caret.rectangle.height > 0;
            end if;
            if Phase = 4 then
               Done := Done and then Snapshot.caret.available;
            end if;
            if Phase > 4 then
               Done := Done and then Published > Before_Viewport
                 and then Snapshot.revision = Expected_Input + 1
                 and then Snapshot.activation_epoch = Expected_Activation;
            elsif Phase > 0 then
               TET.caret_for_test (Editor.all, Caret_Request, Caret_Published, Valid,
                  Position, Affinity, X, Y, Caret_Height, Caret_Revision);
               Done := Done and then Caret_Request = Caret_Published
                 and then Caret_Request > Before_Caret and then Valid
                 and then Position = Expected_Selection.focus_offset
                 and then Caret_Revision = Expected_Document
                 and then X >= 0 and then Y = 0 and then Caret_Height > 0;
            end if;
            if Done then
               Settled := Ada.Real_Time.Clock;
               if Phase = 4 then Base_Caret_X := Snapshot.caret.rectangle.x;
               elsif Phase = 5 then Short_Preedit_X := Snapshot.caret.rectangle.x;
                  Check (Short_Preedit_X > Base_Caret_X, "Preedit caret did not advance");
               elsif Phase = 6 then
                  Check (Snapshot.caret.rectangle.x > Short_Preedit_X,
                         "Updated preedit caret did not advance");
               elsif Phase = 7 then
                  if Snapshot.caret.available then
                     Check (Snapshot.caret.rectangle.x = Base_Caret_X,
                            "Cancelled preedit retained wrong available geometry");
                  else
                     Cancel_Geometry_Unavailable := Cancel_Geometry_Unavailable + 1;
                  end if;
               end if;
               Check (First = 0 and then Residual = 0 and then Height = 480
                 and then Lines > 0 and then Paragraphs = Lines
                 and then Paragraphs <= TET.max_viewport_paragraphs_for_test
                 and then Bytes <= TET.max_viewport_staged_bytes_for_test,
                 "Published staging exceeded owner bounds");
               Peak_Paragraphs := Natural'Max (Peak_Paragraphs, Paragraphs);
               Peak_Bytes := Doc.Offset'Max (Peak_Bytes, Bytes);
               exit;
            end if;
         end if;
         delay 0.001;
      end loop;
      if not Done then
         Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "UNSETTLED_PHASE," & Phase'Image
           & ",PENDING," & Pending'Image & ",IDLE," & Idle'Image);
         if Observed then
            Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "STATE," & Status'Image
              & ",GEN," & Request'Image & "," & Published'Image
              & ",DOC," & Revision'Image & "," & Expected_Document'Image
              & ",INPUT," & Snapshot.revision'Image
              & ",SEL," & Snapshot.selection.anchor_offset'Image & "," & Snapshot.selection.focus_offset'Image
              & ",COMP," & Snapshot.composition.active'Image
              & "," & US.Length (Snapshot.composition.text)'Image
              & ",PROJECTION," & TET.projection_active_for_test (Editor.all)'Image
              & ",CARET," & Snapshot.caret.available'Image
              & "," & Snapshot.caret.rectangle.x'Image
              & "," & Snapshot.caret.rectangle.width'Image
              & "," & Snapshot.caret.rectangle.height'Image);
         end if;
      end if;
      Check (Done, "Exact interaction publication did not settle");
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test (Session);
   end Wait_Published;

   procedure Observe is
      Data : US.Unbounded_String;
      Next : Doc.Offset;
      Revision : Doc.Revision;
      Complete : Boolean;
      Status : Doc.Status;
      Paragraph_Commands : Natural := 0;
      Extra : constant Doc.Offset := Doc.Offset (US.Length (Expected_Text) - Original'Length);
   begin
      Doc.read (Hold, 0, Doc.Offset (US.Length (Expected_Text)), Data, Next,
                Revision, Complete, Status);
      Check (Status = Doc.Success and then Complete and then
        Next = Doc.Offset (US.Length (Expected_Text)) and then Data = Expected_Text
        and then Revision = Expected_Document
        and then Doc.extent (Hold) = Original_Extent + Extra,
        "Exact committed bytes/extent/revision mismatch");
      Clear_Batch;
      Editor.draw (Batch);
      for Command of Batch.commands loop
         if Command.action in RC.Draw_Paragraph | RC.Draw_Selected_Paragraph then
            Paragraph_Commands := Paragraph_Commands + 1;
         end if;
      end loop;
      Check (Paragraph_Commands > 0, "No published paragraph commands");
      Clear_Batch;
      Completed := Completed + 1;
   end Observe;

   procedure Perform (Phase : Positive) is
      Status : TI.Status;
      Accepted : Boolean;
   begin
      Capture_Generations;
      if Phase <= 4 then
         Expected_Selection :=
           (case Phase is when 1 => (1, 1), when 3 => (0, 1), when others => (0, 0));
         Started := Ada.Real_Time.Clock;
         Accepted := TET.request_caret_key_async_for_test
           (Editor.all, Session'Unchecked_Access,
            (if Phase mod 2 = 1 then Guiyom.Events.Standard_Right else Guiyom.Events.Standard_Left),
            extend_selection => Phase >= 3);
         Submitted := Ada.Real_Time.Clock;
         Check (Accepted, "Caret request rejected");
      else
         Transaction := (others => <>);
         TET.input_authority_for_test (Editor.all, Expected_Input, Expected_Activation);
         Transaction.expected_revision := Expected_Input;
         Transaction.activation_epoch := Expected_Activation;
         Expected_Selection := (0, 0);
         Expected_Active := Phase in 5 | 6 | 8;
         Expected_Composition := US.Null_Unbounded_String;
         if Expected_Active then
            Expected_Composition := US.To_Unbounded_String (if Phase = 6 then "한글" else "한");
            Transaction.composition.active := True;
            Transaction.composition.replacement_range := (0, 0);
            Transaction.composition.text := Expected_Composition;
            Transaction.composition.selection :=
              (TI.Offset (US.Length (Expected_Composition)), TI.Offset (US.Length (Expected_Composition)));
         elsif Phase = 9 then
            Transaction.edits.append (TI.Edit'
              (target => (0, 0), replacement => US.To_Unbounded_String ("한")));
            Expected_Document := Expected_Document + 1;
            Expected_Text := US.To_Unbounded_String ("한" & Original);
            Expected_Selection := (3, 3);
         elsif Phase = 10 then
            Transaction.edits.append (TI.Edit'
              (target => (0, 3), replacement => US.Null_Unbounded_String));
            Expected_Document := Expected_Document + 1;
            Expected_Text := US.To_Unbounded_String (Original);
         end if;
         Transaction.selection := Expected_Selection;
         Started := Ada.Real_Time.Clock;
         TET.apply_text_transaction_for_test (Editor.all, Transaction, Status);
         Submitted := Ada.Real_Time.Clock;
         Check (Status = TI.Applied and then Doc.current_revision (Hold) = Expected_Document,
                "Transaction commit failed or mutated preedit document");
      end if;
      Wait_Published (Phase);
      Observe;
   end Perform;
begin
   Check (Ada.Command_Line.Argument_Count = 1, "Expected one document path");
   declare Status : Doc.Status; View : TE.Viewport_Status;
   begin
      Doc.open_posix (Context, Ada.Command_Line.Argument (1), Status);
      Check (Status = Doc.Success, "Document open failed");
      Doc.acquire_hold (Context, Hold, Status);
      Check (Status = Doc.Success, "Document hold failed");
      Original_Extent := Doc.extent (Hold);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (Session); Session_Live := True;
      Window := Guiyom.Widget.Window.create
        (context => Session'Unchecked_Access, initial_client_size => (640, 480),
         title => "CPU interaction baseline");
      Editor := TE.create (Context);
      Pending_Child := Guiyom.Widget.Widget_Access (Editor);
      Window.add_child (Pending_Child); Pending_Child := null;
      Editor.arrange ((0, 0, 640, 480));
      Editor.set_viewport_anchor (0, 0, View);
      Check (View = TE.Presented, "Initial viewport missing");
      Editor.place_caret_at (0, 0, View);
      Check (View = TE.Presented, "Initial caret missing");
      Window.request_widget_focus (Guiyom.Widget.Widget_Access (Editor));
      Wait_Published (0);
   end;
   for Cycle in 1 .. Warmup + Samples loop
      for Phase in 1 .. Phases loop
         Perform (Phase);
         if Cycle > Warmup then
            Submit_Times (Cycle - Warmup, Phase) :=
              Ada.Real_Time.To_Duration (Submitted - Started);
            Settle_Times (Cycle - Warmup, Phase) :=
              Ada.Real_Time.To_Duration (Settled - Started);
         end if;
      end loop;
   end loop;
   Check (Completed = 800 and then Expected_Document = Doc.INITIAL_REVISION + 160,
          "Interaction sequence incomplete");
   Cleanup;
   Ada.Text_IO.Put_Line ("CYCLES,64");
   Ada.Text_IO.Put_Line ("PHASES,10");
   Ada.Text_IO.Put_Line ("COMPLETED_OPERATIONS,800");
   Ada.Text_IO.Put_Line ("DOCUMENT_EDITS,160");
   Ada.Text_IO.Put_Line ("CANCEL_GEOMETRY_UNAVAILABLE," & Cancel_Geometry_Unavailable'Image);
   Ada.Text_IO.Put_Line ("PEAK_PARAGRAPHS," & Peak_Paragraphs'Image);
   Ada.Text_IO.Put_Line ("PEAK_STAGED_BYTES," & Peak_Bytes'Image);
   for Phase in 1 .. Phases loop
      for Cycle in 1 .. Samples loop
         Ada.Text_IO.Put_Line ("PHASE" & Ada.Strings.Fixed.Trim (Positive'Image (Phase), Ada.Strings.Both) & "_SUBMIT_SECONDS,"
           & Cycle'Image & "," & Submit_Times (Cycle, Phase)'Image);
         Ada.Text_IO.Put_Line ("PHASE" & Ada.Strings.Fixed.Trim (Positive'Image (Phase), Ada.Strings.Both) & "_SETTLE_SECONDS,"
           & Cycle'Image & "," & Settle_Times (Cycle, Phase)'Image);
      end loop;
   end loop;
   Ada.Text_IO.Put_Line ("CLEANUP,OK");
exception
   when E : others =>
      declare Saved : Ada.Exceptions.Exception_Occurrence;
      begin
         Ada.Exceptions.Save_Occurrence (Saved, E);
         if not Cleanup_Attempted and then not Uncertain then
            begin Cleanup;
            exception when C : others =>
               Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
                 "CLEANUP_FAILURE," & Ada.Exceptions.Exception_Information (C));
            end;
         end if;
         Ada.Exceptions.Reraise_Occurrence (Saved);
      end;
end Cpu_Interaction_Probe;

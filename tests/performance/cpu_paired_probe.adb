-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- Shared Runtime, independent Session executors; no native presentation.
with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Real_Time;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Clair.Status;
with Guiyom;
with Guiyom.Display;
with Guiyom.Display.Reference_Provider;
with Guiyom.Display.Resource_Pool.Tester;
with Guiyom.Raster_Allocation;
with Guiyom.Render_Commands;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Runtime;
with Guiyom.Session;
with Guiyom.Session.Tester;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Text_Document;
with Guiyom.Text_Input;
with Guiyom.Widget;
with Guiyom.Widget.Window;
with Guiyom.Widget.Text_Editor;
with Guiyom.Widget.Text_Editor.Tester;
with Interfaces;

procedure Cpu_Paired_Probe is
   package Doc renames Guiyom.Text_Document;
   package TE renames Guiyom.Widget.Text_Editor;
   package TET renames Guiyom.Widget.Text_Editor.Tester;
   package Fixture renames Guiyom.Rendering_Profile.Skia.Test_Fixture;
   package Commands renames Guiyom.Render_Commands;
   use type Clair.Status.Code;
   use type Ada.Real_Time.Time;
   use type Doc.Status;
   use type TE.Viewport_Status;
   use type Guiyom.Text_Input.Status;
   use type Guiyom.Text_Input.Selection;
   use type Guiyom.Widget.Widget_Access;
   use type Guiyom.Runtime.State;
   use type Guiyom.Raster_Allocation.Budget_Access;
   use type Guiyom.Coord;
   use type Interfaces.Unsigned_64;
   use type Commands.Action;
   Original : constant String := "Guiyom office ffi AV 한글 日本語 العربية 😀" & ASCII.LF;
   Line_Bytes : constant Doc.Offset := Original'Length;
   function Sample_Count return Positive is
      Value : Positive := 128;
   begin
      if Ada.Command_Line.Argument_Count not in 2 .. 3 then
         raise Constraint_Error with "Expected two file paths and optional round count";
      end if;
      if Ada.Command_Line.Argument_Count = 3 then
         Value := Positive'Value (Ada.Command_Line.Argument (3));
      end if;
      if Value not in 128 .. 65_536 then
         raise Constraint_Error with "Round count must be between 128 and 65536";
      end if;
      return Value;
   end Sample_Count;
   -- Admission precedes all size-dependent timing arrays; at most four 65536 series.
   Samples : constant Positive := Sample_Count;
   Soak : constant Boolean := Ada.Command_Line.Argument_Count = 3;
   Warmup : constant := 16;
   type Series is array (1 .. Samples) of Duration;
   type Participant is limited record
      Session : aliased Guiyom.Session.Context;
      Session_Live : Boolean := False;
      Context : Doc.Context;
      Hold : Doc.Hold;
      Window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
      Editor : TE.Text_Editor_Access;
      Pending : Guiyom.Widget.Widget_Access := null;
      Transaction : Guiyom.Text_Input.Transaction;
      Expected : Doc.Revision := Doc.INITIAL_REVISION;
      Expected_Char : Character := 'G';
      Original_Extent : Doc.Offset := 0;
      Started, Committed, Published : Ada.Real_Time.Time;
      Commit_Times, Publication_Times : Series;
      Completed : Natural := 0;
      Wide_Selection : Guiyom.Coord := 0;
      Peak_Paragraphs : Natural := 0;
      Peak_Bytes : Doc.Offset := 0;
   end record;
   People : array (1 .. 2) of Participant;
   Display_Owner : Guiyom.Display.Reference_Provider.Provider_Owner;
   Profile_Owner : Fixture.Context;
   Runtime : aliased Guiyom.Runtime.Context;
   Display_Live, Profile_Live, Runtime_Live : Boolean := False;
   Cleanup_Attempted, Destruction_Uncertain : Boolean := False;
   Batch : Commands.Batch;
   Budget_A, Budget_B : Guiyom.Raster_Allocation.Budget_Access;
   Peer_Close_Seconds : Duration;
   Soak_Started : Ada.Real_Time.Time;

   procedure Check (Condition : Boolean; Message : String) is
   begin if not Condition then raise Program_Error with Message; end if; end Check;
   procedure Okay (Status : Clair.Status.Code) is
   begin Check (Status = Clair.Status.OK, "Provider lifecycle failure"); end Okay;

   procedure Close_Participant (Index : Positive) is
      P : Participant renames People (Index);
   begin
      Check (not Destruction_Uncertain, "Ambiguous destruction must not be retried");
      if P.Pending /= null then
         if P.Pending.get_parent = null then
            Destruction_Uncertain := True;
            Guiyom.Widget.destroy (P.Pending);
            Destruction_Uncertain := False;
         else P.Pending := null; end if;
      end if;
      if not P.Window.is_null then
         Destruction_Uncertain := True;
         Guiyom.Widget.Window.destroy (P.Window);
         Destruction_Uncertain := False;
      end if;
      if P.Session_Live then
         Destruction_Uncertain := True;
         Guiyom.Session.finalize (P.Session);
         P.Session_Live := False;
         Destruction_Uncertain := False;
         Check (Guiyom.Session.is_closed (P.Session), "Session did not close");
      end if;
      if Doc.is_active (P.Hold) then
         Destruction_Uncertain := True;
         Doc.release (P.Hold);
         Destruction_Uncertain := False;
      end if;
      Destruction_Uncertain := True;
      Doc.close (P.Context);
      Destruction_Uncertain := False;
      Check (not Doc.is_active (P.Hold) and then not Doc.is_open (P.Context),
             "Document did not close");
   end Close_Participant;

   procedure Cleanup is
   begin
      Check (not Cleanup_Attempted, "Cleanup must not be retried");
      Cleanup_Attempted := True;
      Check (not Destruction_Uncertain, "Stopping after uncertain destructive outcome");
      Commands.clear (Batch);
      for Index in People'Range loop Close_Participant (Index); end loop;
      if Runtime_Live then
         Check (Guiyom.Runtime.get_active_session_count (Runtime) = 0,
                "Runtime still has Session leases");
         if Budget_A /= null then
         declare
            State : constant Guiyom.Raster_Allocation.Budget_Snapshot :=
              Guiyom.Raster_Allocation.snapshot (Budget_A.all);
         begin
            Check (State.reserved_bytes = 0 and then State.waiter_count = 0
                   and then State.granted_waiter_count = 0, "Shared budget not empty");
         end;
         end if;
         Destruction_Uncertain := True;
         Okay (Guiyom.Runtime.shutdown (Runtime));
         Okay (Guiyom.Runtime.finalize (Runtime));
         Runtime_Live := False;
         Destruction_Uncertain := False;
         Check (Guiyom.Runtime.get_state (Runtime) = Guiyom.Runtime.Uninitialized,
                "Runtime did not finalize");
      end if;
      if Profile_Live then
         Destruction_Uncertain := True;
         Okay (Fixture.finalize (Profile_Owner));
         Profile_Live := False;
         Destruction_Uncertain := False;
      end if;
      if Display_Live then
         Destruction_Uncertain := True;
         Okay (Guiyom.Display.Reference_Provider.destroy_provider (Display_Owner));
         Display_Live := False;
         Destruction_Uncertain := False;
      end if;
      Check (Fixture.is_empty (Profile_Owner), "Profile did not settle empty");
   end Cleanup;

   procedure Observe (Index : Positive) is
      P : Participant renames People (Index);
      Request, Published : Interfaces.Unsigned_64;
      First, Staged, Line_Start, Segment_Start, Segment_End : Doc.Offset;
      Residual, Height, Line_Height : Guiyom.Extent;
      Lines, Paragraphs : Natural;
      Revision : Doc.Revision;
      Y : Guiyom.Coord;
      Valid, Complete : Boolean;
      Data : Ada.Strings.Unbounded.Unbounded_String;
      Next : Doc.Offset;
      Status : Doc.Status;
      Selected : Natural := 0;
      Width : Guiyom.Coord := 0;
   begin
      TET.snapshot_for_test (P.Editor.all, Request, Published, First, Residual,
        Height, Lines, Staged, Revision, Paragraphs);
      Check (Request = Published and then First = 0 and then Residual = 0
        and then Height = 480 and then Lines > 0 and then Paragraphs = Lines
        and then Paragraphs <= TET.max_viewport_paragraphs_for_test
        and then Staged <= TET.max_viewport_staged_bytes_for_test
        and then Revision = P.Expected, "Viewport publication mismatch");
      TET.line_for_test (P.Editor.all, 1, Line_Start, Segment_Start, Segment_End,
                        Y, Line_Height, Valid);
      Check (Valid and then Line_Start = 0 and then Segment_Start = 0
        and then Segment_End = Line_Bytes - 1 and then Y = 0 and then Line_Height > 0,
        "Published line mismatch");
      Doc.read (P.Hold, 0, Line_Bytes, Data, Next, Revision, Complete, Status);
      Check (Status = Doc.Success and then Complete and then Next = Line_Bytes
        and then Revision = P.Expected and then Doc.extent (P.Hold) = P.Original_Extent
        and then Ada.Strings.Unbounded.To_String (Data) =
          String'(1 => P.Expected_Char) & Original (2 .. Original'Last),
        "Committed full line/extent mismatch");
      Commands.clear (Batch);
      P.Editor.draw (Batch);
      for Command of Batch.commands loop
         if Command.action = Commands.Draw_Selected_Paragraph then
            Selected := Selected + 1;
            for Rectangle of Command.selection_rectangles loop
               Width := Width + Rectangle.width;
            end loop;
         end if;
      end loop;
      Check (Selected = 1 and then Width > 0, "Selected geometry missing");
      if P.Transaction.selection = (0, 6) then P.Wide_Selection := Width;
      else Check (Width < P.Wide_Selection, "Narrow selection geometry did not change"); end if;
      Commands.clear (Batch);
      P.Peak_Paragraphs := Natural'Max (P.Peak_Paragraphs, Paragraphs);
      P.Peak_Bytes := Doc.Offset'Max (P.Peak_Bytes, Staged);
      P.Completed := P.Completed + 1;
   end Observe;

   procedure Submit (Index, Round : Positive) is
      P : Participant renames People (Index);
      Status : Guiyom.Text_Input.Status;
      Current : Guiyom.Text_Input.Revision;
      Activation : Guiyom.Text_Input.Activation_Epoch;
   begin
      P.Transaction := (others => <>);
      TET.input_authority_for_test
        (P.Editor.all, P.Transaction.expected_revision, P.Transaction.activation_epoch);
      P.Expected_Char := (if Round mod 2 = 1 then 'H' else 'G');
      P.Transaction.edits.append (Guiyom.Text_Input.Edit'
        (target => (0, 1), replacement => Ada.Strings.Unbounded.To_Unbounded_String
           (String'(1 => P.Expected_Char))));
      P.Transaction.selection := (0, (if Round mod 2 = 1 then 6 else 3));
      P.Expected := P.Expected + 1;
      P.Started := Ada.Real_Time.Clock;
      TET.apply_text_transaction_for_test (P.Editor.all, P.Transaction, Status);
      P.Committed := Ada.Real_Time.Clock;
      TET.input_authority_for_test (P.Editor.all, Current, Activation);
      Check (Status = Guiyom.Text_Input.Applied
        and then Current = P.Transaction.expected_revision + 1
        and then Activation = P.Transaction.activation_epoch
        and then Doc.current_revision (P.Hold) = P.Expected,
        "Immediate transaction authority mismatch");
   end Submit;

   procedure Settle (First : Positive; Only_Peer : Boolean := False) is
      Done : array (1 .. 2) of Boolean := [others => False];
      Pending, Idle : Boolean;
      Admission : TE.Viewport_Status;
      Snapshot : Guiyom.Text_Input.Snapshot;
      Status : Guiyom.Text_Input.Status;
      Request, Published : Interfaces.Unsigned_64;
      Start, Staged : Doc.Offset;
      Residual, Height : Guiyom.Extent;
      Lines, Paragraphs : Natural;
      Revision : Doc.Revision;
   begin
      if Only_Peer then Done (1) := True; end if;
      for Attempt in 1 .. 5000 loop
         for Turn in 0 .. 1 loop
            declare
               Index : constant Positive := (if Turn = 0 then First else 3 - First);
               P : Participant renames People (Index);
            begin
               if not Done (Index) then
                  Guiyom.Session.Tester.process_event_queue_opportunity_for_test (P.Session);
                  TET.pending_restage_for_test (P.Editor.all, Pending, Admission);
                  Idle := Guiyom.Session.Tester.blocking_work_is_idle_for_test (P.Session);
                  Check (Admission not in TE.Closed | TE.Invalid_Range | TE.Invalid_UTF8 |
                    TE.Resource_Limited | TE.Io_Failure | TE.Unsupported | TE.Stale |
                    TE.Limit_Exceeded, "Terminal restage failure");
                  Check (not Guiyom.Session.Tester.blocking_failure_pending_for_test (P.Session),
                    "Blocking worker failed");
                  if not Pending and then Idle then
                     TET.snapshot_for_test (P.Editor.all, Request, Published, Start, Residual,
                       Height, Lines, Staged, Revision, Paragraphs);
                     TET.capture_text_snapshot_for_test (P.Editor.all, Snapshot, Status);
                     Check (Request = Published and then Revision = P.Expected
                       and then Status = Guiyom.Text_Input.Applied
                       and then Snapshot.revision = P.Transaction.expected_revision + 1
                       and then Snapshot.selection = P.Transaction.selection,
                       "Settled owner did not publish exact transaction");
                     P.Published := Ada.Real_Time.Clock;
                     Done (Index) := True;
                     Guiyom.Session.Tester.process_maintenance_opportunity_for_test (P.Session);
                  end if;
               end if;
            end;
         end loop;
         exit when Done (1) and then Done (2);
         delay 0.001;
      end loop;
      Check (Done (1) and then Done (2), "Paired owners did not make bounded progress");
   end Settle;
   procedure Checkpoint (Round : Natural) is
      State : constant Guiyom.Raster_Allocation.Budget_Snapshot :=
        Guiyom.Raster_Allocation.snapshot (Budget_A.all);
      Pending : Boolean;
      Admission : TE.Viewport_Status;
      Request, Published : Interfaces.Unsigned_64;
      First, Staged : Doc.Offset;
      Residual, Height : Guiyom.Extent;
      Lines, Paragraphs : Natural;
      Revision : Doc.Revision;
   begin
      Check (State.active and then State.reserved_bytes = 0
        and then State.waiter_count = 0 and then State.granted_waiter_count = 0,
        "Unexpected shared budget activity in non-raster soak");
      Check (Guiyom.Runtime.get_active_session_count (Runtime) = 2,
        "Soak changed Runtime Session ownership");
      for Index in People'Range loop
         TET.pending_restage_for_test (People (Index).Editor.all, Pending, Admission);
         TET.snapshot_for_test (People (Index).Editor.all, Request, Published, First,
           Residual, Height, Lines, Staged, Revision, Paragraphs);
         Check (not Pending and then
           Guiyom.Session.Tester.blocking_work_is_idle_for_test (People (Index).Session)
           and then Revision = People (Index).Expected and then Request = Published,
           "Checkpoint does not represent settled exact publication");
         Ada.Text_IO.Put_Line ("CHECKPOINT," & Round'Image & "," & Index'Image & ","
           & Ada.Real_Time.To_Duration (Ada.Real_Time.Clock - Soak_Started)'Image & ","
           & Revision'Image & "," & Request'Image & "," & Published'Image & ","
           & Paragraphs'Image & "," & Staged'Image & ",FALSE,TRUE,"
           & State.reserved_bytes'Image & "," & State.waiter_count'Image & ","
           & State.granted_waiter_count'Image & "," & People (Index).Completed'Image);
      end loop;
      Ada.Text_IO.Flush;
   end Checkpoint;
begin
   Okay (Guiyom.Display.Reference_Provider.create_provider (Display_Owner));
   Display_Live := True;
   Okay (Fixture.initialize (Profile_Owner)); Profile_Live := True;
   Okay (Guiyom.Runtime.initialize
     (Runtime, Guiyom.Display.Reference_Provider.get_provider (Display_Owner),
      Fixture.get_profile (Profile_Owner)));
   Runtime_Live := True;
   for Index in People'Range loop
      declare
         P : Participant renames People (Index);
         Status : Doc.Status;
         View : TE.Viewport_Status;
      begin
         Doc.open_posix (P.Context, Ada.Command_Line.Argument (Index), Status);
         Check (Status = Doc.Success, "Document open failed");
         Doc.acquire_hold (P.Context, P.Hold, Status);
         Check (Status = Doc.Success, "Document hold failed");
         P.Original_Extent := Doc.extent (P.Hold);
         Guiyom.Session.initialize (P.Session, Runtime); P.Session_Live := True;
         P.Window := Guiyom.Widget.Window.create
           (context => P.Session'Unchecked_Access, initial_client_size => (640, 480),
            title => "CPU paired Session baseline");
         P.Editor := TE.create (P.Context);
         P.Pending := Guiyom.Widget.Widget_Access (P.Editor);
         P.Window.add_child (P.Pending); P.Pending := null;
         P.Editor.arrange ((0, 0, 640, 480));
         P.Editor.set_viewport_anchor (0, 0, View);
         Check (View = TE.Presented, "Initial viewport missing");
         P.Window.request_widget_focus (Guiyom.Widget.Widget_Access (P.Editor));
         declare
            Pending : Boolean := True;
            Idle : Boolean := False;
            Admission : TE.Viewport_Status;
            Snapshot : Guiyom.Text_Input.Snapshot;
            Input_Status : Guiyom.Text_Input.Status;
         begin
            for Attempt in 1 .. 5000 loop
               Guiyom.Session.Tester.process_event_queue_opportunity_for_test (P.Session);
               TET.pending_restage_for_test (P.Editor.all, Pending, Admission);
               Idle := Guiyom.Session.Tester.blocking_work_is_idle_for_test (P.Session);
               exit when not Pending and then Idle;
               delay 0.001;
            end loop;
            Check (not Pending and then Idle and then P.Editor.is_focused,
                   "Initial focused staging did not settle");
            TET.capture_text_snapshot_for_test (P.Editor.all, Snapshot, Input_Status);
            Check (Input_Status = Guiyom.Text_Input.Applied,
                   "Initial focused projection missing");
         end;
      end;
   end loop;
   Check (Guiyom.Runtime.get_active_session_count (Runtime) = 2,
          "Both Sessions must share one Runtime");
   Budget_A := Guiyom.Display.Resource_Pool.Tester.raster_budget_control_for_test
     (Guiyom.Session.Widget_Bridge.get_display (People (1).Session).all);
   Budget_B := Guiyom.Display.Resource_Pool.Tester.raster_budget_control_for_test
     (Guiyom.Session.Widget_Bridge.get_display (People (2).Session).all);
   Check (Budget_A /= null and then Budget_A = Budget_B, "Runtime budget identity differs");

   Soak_Started := Ada.Real_Time.Clock;
   if Soak then
      Ada.Text_IO.Put_Line ("SOAK_ROUNDS," & Samples'Image);
      Ada.Text_IO.Put_Line ("SOAK_WARMUP," & Warmup'Image);
      Ada.Text_IO.Flush;
   end if;
   -- Initial focused staging: use the same positive transaction publication path.
   for Round in 1 .. Samples + Warmup loop
      declare First : constant Positive := (if ((Round - 1) / 2) mod 2 = 0 then 1 else 2);
      begin
         Submit (First, Round); Submit (3 - First, Round);
         Settle (First);
         for Index in People'Range loop
            Observe (Index);
            if Round > Warmup then
               People (Index).Commit_Times (Round - Warmup) :=
                 Ada.Real_Time.To_Duration (People (Index).Committed - People (Index).Started);
               People (Index).Publication_Times (Round - Warmup) :=
                 Ada.Real_Time.To_Duration (People (Index).Published - People (Index).Started);
            end if;
         end loop;
         if Soak and then Round >= Warmup and then
           ((Round - Warmup) mod 1024 = 0 or else Round = Samples + Warmup)
         then Checkpoint (Round - Warmup); end if;
      end;
   end loop;
   declare Started : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
   begin Close_Participant (1);
      Peer_Close_Seconds := Ada.Real_Time.To_Duration (Ada.Real_Time.Clock - Started);
   end;
   Check (Guiyom.Runtime.get_active_session_count (Runtime) = 1,
          "Peer Runtime lease was not preserved");
   for Round in Samples + Warmup + 1 .. Samples + Warmup + 16 loop
      Submit (2, Round); Settle (2, Only_Peer => True); Observe (2);
   end loop;
   Check (People (1).Completed = Samples + Warmup and then People (2).Completed = Samples + Warmup + 16,
          "Per-owner completion counts differ");
   Cleanup;
   Ada.Text_IO.Put_Line ("SHARED_RUNTIME_SESSIONS,2");
   Ada.Text_IO.Put_Line ("SHARED_BUDGET,TRUE");
   Ada.Text_IO.Put_Line ("OWNER1_COMPLETIONS," & People (1).Completed'Image);
   Ada.Text_IO.Put_Line ("OWNER2_COMPLETIONS," & People (2).Completed'Image);
   Ada.Text_IO.Put_Line ("PEER_AFTER_CLOSE,16");
   Ada.Text_IO.Put_Line ("PEER_CLOSE_SECONDS," & Peer_Close_Seconds'Image);
   Ada.Text_IO.Put_Line ("FINAL_RUNTIME_SESSIONS,0");
   for Index in People'Range loop
      Ada.Text_IO.Put_Line ("OWNER" & Character'Val (Character'Pos ('0') + Index)
        & "_PEAK_PARAGRAPHS," & People (Index).Peak_Paragraphs'Image);
      Ada.Text_IO.Put_Line ("OWNER" & Character'Val (Character'Pos ('0') + Index)
        & "_PEAK_STAGED_BYTES," & People (Index).Peak_Bytes'Image);
      for Sample in 1 .. Samples loop
         Ada.Text_IO.Put_Line ("OWNER" & Character'Val (Character'Pos ('0') + Index)
           & "_COMMIT_SECONDS," & Sample'Image & "," & People (Index).Commit_Times (Sample)'Image);
         Ada.Text_IO.Put_Line ("OWNER" & Character'Val (Character'Pos ('0') + Index)
           & "_PUBLICATION_SECONDS," & Sample'Image & "," & People (Index).Publication_Times (Sample)'Image);
      end loop;
   end loop;
   Ada.Text_IO.Put_Line ("CLEANUP,OK");
exception
   when E : others =>
      declare Saved : Ada.Exceptions.Exception_Occurrence;
      begin
         Ada.Exceptions.Save_Occurrence (Saved, E);
         if not Cleanup_Attempted then
            begin Cleanup;
            exception when C : others =>
               Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
                 "CLEANUP_FAILURE," & Ada.Exceptions.Exception_Information (C));
            end;
         end if;
         Ada.Exceptions.Reraise_Occurrence (Saved);
      end;
end Cpu_Paired_Probe;

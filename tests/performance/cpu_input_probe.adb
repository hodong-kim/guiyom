-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- Explicit CPU component baseline; see tests/performance/README.md.
with Ada.Command_Line;
with Guiyom.Text_Document;
with Guiyom.Widget.Text_Editor;
with Guiyom.Widget.Text_Editor.Tester;
with Guiyom.Widget;
with Guiyom.Widget.Window;
with Guiyom.Session;
with Guiyom.Session.Tester;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Text_Input;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Ada.Real_Time;
with Ada.Exceptions;
with Clair.Status;
with Guiyom;
with Guiyom.Renderer;
with Guiyom.Renderer_Factory;
with Guiyom.Render_Commands;
with Guiyom.Render_Resources;
with Guiyom.Rendering_Profile;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Interfaces;
with System.Address_To_Access_Conversions;

procedure Cpu_Input_Probe is
  use type Clair.Status.Code;
  use type Guiyom.Coord;
  use type Guiyom.Widget.Widget_Access;
  use type Ada.Real_Time.Time;
  use type Guiyom.Renderer.Renderer_Access;
  use type Guiyom.Renderer.Render_Target_Generation;
  use type Interfaces.Unsigned_32;
  use type Interfaces.Unsigned_64;
  package Commands renames Guiyom.Render_Commands;
  package Fixture renames Guiyom.Rendering_Profile.Skia.Test_Fixture;
  Width : constant Positive := 640;
  Height : constant Positive := 480;
  package Document renames Guiyom.Text_Document;
  package TE renames Guiyom.Widget.Text_Editor;
  package TET renames Guiyom.Widget.Text_Editor.Tester;
  use type Document.Status;
  use type TE.Viewport_Status;
  Context : Document.Context;
  Hold : Document.Hold;
  Document_Status : Document.Status;
  View_Status : TE.Viewport_Status;
  Editor : TE.Text_Editor_Access;
  Pending_Editor : Guiyom.Widget.Widget_Access := null;
  Session : aliased Guiyom.Session.Context;
  Session_Ready : Boolean := False;
  Window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
  Transaction : Guiyom.Text_Input.Transaction;
  Text_Status : Guiyom.Text_Input.Status;
  Text_Snapshot : Guiyom.Text_Input.Snapshot;
  use type Guiyom.Text_Input.Status;
  use type Guiyom.Text_Input.Selection;
  use type Commands.Action;
  Expected_Revision : Document.Revision := Document.INITIAL_REVISION;
  Expected_Char : Character := 'G';
  Original_Line : constant String := "Guiyom office ffi AV 한글 日本語 العربية 😀" & ASCII.LF;
  Original_Extent : Document.Offset;
  Last_Admission : TE.Viewport_Status;
  Selection : Guiyom.Text_Input.Selection;
  Composition_Active : Boolean;
  Composition_Bytes, Composition_Attributes : Natural;
  Composition_Start, Composition_End : Guiyom.Text_Input.Offset;
  Wide_Selection : Guiyom.Coord := 0;
  Commit_Started : Ada.Real_Time.Time;
  Line_Bytes : constant Document.Offset := Document.Offset'Value(Ada.Command_Line.Argument(2));
  Request_Gen, Published_Gen : Interfaces.Unsigned_64;
  First_Line, Staged : Document.Offset;
  Residual, View_Height : Guiyom.Extent;
  Lines, Paragraphs, Peak_Lines, Peak_Paragraphs : Natural := 0;
  Revision : Document.Revision;
  Peak_Staged : Document.Offset := 0;
  First_Viewport : Duration;
  Samples : constant := 240;
  Warmup : constant := 16;
  type Pixel_Buffer is array (0 .. Width * Height - 1) of Interfaces.Unsigned_32;
  package Pixels is new System.Address_To_Access_Conversions(Pixel_Buffer);
  Owner : Fixture.Context;
  Lease : Guiyom.Rendering_Profile.Profile_Lease;
  Factory : Guiyom.Renderer_Factory.Factory_Access;

  Renderer : Guiyom.Renderer.Renderer_Access := null;

  Resource : Guiyom.Render_Resources.Paragraph_Reference;
  Batch : Commands.Batch;
  Ready : Boolean := False;
  Cleanup_Attempted : Boolean := False;
  Started : Ada.Real_Time.Time;
  type Timings is array (Positive range <>) of Duration;
  Values, Arranging, Snapshotting, Committing : Timings(1 .. Samples);
  Cold_Create : Duration := 0.0;
  Hash, Previous_Hash : Interfaces.Unsigned_64 := 0;
  Ink : Natural := 0;

  procedure Check(Condition : Boolean; Message : String) is
  begin
    if not Condition then raise Program_Error with Message; end if;
  end Check;
  procedure Okay(Status : Clair.Status.Code) is
  begin Check(Status = Clair.Status.OK, "Provider operation failed"); end Okay;
  procedure Cleanup is
  begin
    Check(not Cleanup_Attempted, "Cleanup must not be retried");
    Cleanup_Attempted := True;
    Guiyom.Render_Resources.clear(Resource);
    Commands.clear(Batch);
    if Pending_Editor /= null then
      if Pending_Editor.get_parent = null then Guiyom.Widget.destroy(Pending_Editor);
      else Pending_Editor := null; end if;
    end if;
    if not Window.is_null then Guiyom.Widget.Window.destroy(Window); end if;
    if Session_Ready then
      Guiyom.Session.Reference_Runtime_Fixture.finalize(Session);
      Session_Ready:=False;
    end if;
    if Document.is_active(Hold) then Document.release(Hold); end if;
    Document.close(Context);
    Check(not Document.is_active(Hold) and then not Document.is_open(Context),
          "Document ownership did not settle");
    if Renderer /= null then Okay(Factory.destroy_renderer(Renderer)); end if;
    if Guiyom.Rendering_Profile.is_active(Lease) then
      Okay(Guiyom.Rendering_Profile.release(Lease));
    end if;
    if Ready then Okay(Fixture.finalize(Owner)); Ready := False; end if;
    Check(Fixture.is_empty(Owner), "Profile did not settle empty");
  end Cleanup;
  procedure Verify is
    Data : constant Pixels.Object_Pointer := Pixels.To_Pointer(Renderer.get_pixels(0));
  begin
    Check(Renderer.frame_target_generation(0) = Renderer.current_target_generation,
          "Incomplete raster frame");
    Check(Renderer.get_buffer_width(0) = Width and then
          Renderer.get_buffer_height(0) = Height, "Wrong raster extent");

    Hash := 16#CBF29CE484222325#;
    Ink := 0;
    for Pixel of Data.all loop
      Hash := (Hash xor Interfaces.Unsigned_64(Pixel)) * 16#100000001B3#;
      if Pixel /= 16#FFFF_FFFF# then Ink := Ink + 1; end if;
    end loop;
    Check(Ink > 0, "Missing/unexpected scene ink");

  end Verify;
  procedure Observe(Position : Document.Offset) is
    Line_Start, Segment_Start, Segment_End : Document.Offset;
    Y : Guiyom.Coord;
    H : Guiyom.Extent;
    Valid : Boolean;
  begin
    TET.snapshot_for_test(Editor.all,Request_Gen,Published_Gen,First_Line,Residual,
      View_Height,Lines,Staged,Revision,Paragraphs);
    Check(Request_Gen=Published_Gen and then
      First_Line=Position and then Residual=0 and then View_Height=Guiyom.Extent(Height) and then
      Lines>0 and then Lines<=TET.max_viewport_paragraphs_for_test and then
      Paragraphs=Lines and then Staged<=TET.max_viewport_staged_bytes_for_test and then
      Revision=Document.current_revision(Hold),"Viewport publication oracle");
    TET.line_for_test(Editor.all,1,Line_Start,Segment_Start,Segment_End,Y,H,Valid);
    Check(Valid and then Line_Start=Position and then Segment_Start=Position and then
      Segment_End=Position+Line_Bytes-1 and then Y=0 and then H>0,"Line range oracle");
    Peak_Lines:=Natural'Max(Peak_Lines,Lines);
    Peak_Paragraphs:=Natural'Max(Peak_Paragraphs,Paragraphs);
    Peak_Staged:=Document.Offset'Max(Peak_Staged,Staged);
  end Observe;
  procedure Wait_Settled is
    Pending, Idle : Boolean:=True;
    Admission : TE.Viewport_Status;
  begin
    for Attempt in 1..5000 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test(Session);
      TET.pending_restage_for_test(Editor.all,Pending,Admission);
      Idle:=Guiyom.Session.Tester.blocking_work_is_idle_for_test(Session);
      exit when not Pending and then Idle;
      delay 0.001;
    end loop;
    Check(not Pending and then Idle,"Session restage did not settle");
    Last_Admission:=Admission;
    Check(Admission not in TE.Closed | TE.Invalid_Range | TE.Invalid_UTF8 |
      TE.Resource_Limited | TE.Io_Failure | TE.Unsupported | TE.Stale | TE.Limit_Exceeded,
      "Terminal restage admission failure");
    Check(not Guiyom.Session.Tester.blocking_failure_pending_for_test(Session),
      "Session blocking work failed");
    Guiyom.Session.Tester.process_maintenance_opportunity_for_test(Session);
  end Wait_Settled;
  procedure Check_Input is
    Data : Ada.Strings.Unbounded.Unbounded_String;
    Next : Document.Offset;
    Current : Document.Revision;
    Complete : Boolean;
  begin
    TET.input_state_for_test(Editor.all,Selection,Composition_Active,Composition_Bytes,
      Composition_Start,Composition_End,Composition_Attributes);
    Check(Selection=Transaction.selection and then not Composition_Active,
      "Committed selection mismatch");
    Document.read(Hold,0,Line_Bytes,Data,Next,Current,Complete,Document_Status);
    Check(Document_Status=Document.Success and then Complete and then Next=Line_Bytes and then
      Current=Expected_Revision and then
      Ada.Strings.Unbounded.To_String(Data)=String'(1=>Expected_Char) & Original_Line(2..Original_Line'Last) and then
      Document.extent(Hold)=Original_Extent,
      "Committed document mismatch");
  end Check_Input;
begin
  Check(Line_Bytes=Original_Line'Length,"Invalid line bytes");
  Started := Ada.Real_Time.Clock;
  Okay(Fixture.initialize(Owner)); Ready := True;
  Okay(Guiyom.Rendering_Profile.acquire(Fixture.get_profile(Owner).all, Lease));
  Factory := Guiyom.Renderer_Factory.from_provider
    (Guiyom.Rendering_Profile.get_graphics_provider(Lease));
  Okay(Factory.create_renderer(Width, Height, Renderer));
  Cold_Create := Ada.Real_Time.To_Duration(Ada.Real_Time.Clock - Started);

  Document.open_posix(Context,Ada.Command_Line.Argument(1),Document_Status);
  Check(Document_Status=Document.Success,"Document open failed");
  Document.acquire_hold(Context,Hold,Document_Status);
  Check(Document_Status=Document.Success,"Document hold failed");
  Original_Extent:=Document.extent(Hold);
  Guiyom.Session.Reference_Runtime_Fixture.initialize(Session); Session_Ready:=True;
  Window:=Guiyom.Widget.Window.create(context=>Session'unchecked_access,
    initial_client_size=>(640,480),title=>"CPU input baseline");
  Editor:=TE.create(Context);
  Pending_Editor:=Guiyom.Widget.Widget_Access(Editor);
  Window.add_child(Pending_Editor); Pending_Editor:=null;
  Editor.arrange((0,0,Guiyom.Extent(Width),Guiyom.Extent(Height)));
  Started:=Ada.Real_Time.Clock;
  Editor.set_viewport_anchor(0,0,View_Status);
  First_Viewport:=Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Started);
  Check(View_Status=TE.Presented,"Initial anchor failed");
  Observe(0);
  Window.request_widget_focus(Guiyom.Widget.Widget_Access(Editor));
  Wait_Settled;
  Check(Editor.is_focused,"Editor focus missing");
  TET.capture_text_snapshot_for_test(Editor.all,Text_Snapshot,Text_Status);
  Check(Text_Status=Guiyom.Text_Input.Applied,"Focused input snapshot missing");
  for I in 1 .. Samples+Warmup loop
    Commands.clear(Batch);
    Batch.commands.append(Commands.Command'(action=>Commands.Clear,clear_color=>Guiyom.COLOR_WHITE));
    Transaction:=(others=><>);
    TET.input_authority_for_test(Editor.all,Transaction.expected_revision,Transaction.activation_epoch);
    if I mod 2=1 then
      Expected_Char:=(if I mod 4=1 then 'H' else 'G');
      Transaction.edits.append(Guiyom.Text_Input.Edit'(
        target=>(0,1),replacement=>Ada.Strings.Unbounded.To_Unbounded_String(String'(1=>Expected_Char))));
      Expected_Revision:=Expected_Revision+1;
      Transaction.selection:=(0,6);
    else
      Transaction.selection:=(0,3);
    end if;
    Commit_Started:=Ada.Real_Time.Clock;
    TET.apply_text_transaction_for_test(Editor.all,Transaction,Text_Status);
    if I>Warmup then Committing(I-Warmup):=Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Commit_Started); end if;
    Check(Text_Status=Guiyom.Text_Input.Applied,"Transaction rejected");
    declare
      Current_Revision : Guiyom.Text_Input.Revision;
      Current_Activation : Guiyom.Text_Input.Activation_Epoch;
    begin
      TET.input_authority_for_test(Editor.all,Current_Revision,Current_Activation);
      TET.input_state_for_test(Editor.all,Selection,Composition_Active,Composition_Bytes,
        Composition_Start,Composition_End,Composition_Attributes);
      Check(Current_Revision=Transaction.expected_revision+1 and then
        Current_Activation=Transaction.activation_epoch and then
        Selection=Transaction.selection and then Document.current_revision(Hold)=Expected_Revision,
        "Immediate transaction authority mismatch");
    end;
    Wait_Settled;
    if I>Warmup then Arranging(I-Warmup):=Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Commit_Started); end if;
    Observe(0);
    Check_Input;
    TET.capture_text_snapshot_for_test(Editor.all,Text_Snapshot,Text_Status);
    Check(Text_Status=Guiyom.Text_Input.Applied and then
      Text_Snapshot.revision=Transaction.expected_revision+1 and then
      Text_Snapshot.selection=Transaction.selection,"Input projection did not update");
    Started:=Ada.Real_Time.Clock;
    Editor.draw(Batch);
    if I>Warmup then Snapshotting(I-Warmup):=Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Started); end if;
    declare
      Selected : Natural:=0;
      Selected_Width : Guiyom.Coord:=0;
    begin
      for Command of Batch.commands loop
        if Command.action=Commands.Draw_Selected_Paragraph then
          Selected:=Selected+1;
          for Index in Command.selection_rectangles.First_Index..Command.selection_rectangles.Last_Index loop
            Selected_Width:=Selected_Width+Command.selection_rectangles.Element(Index).width;
          end loop;
        end if;
      end loop;
      Check(Selected=1 and then Selected_Width>0,"Automatic selection geometry missing");
      if I mod 2=1 then Wide_Selection:=Selected_Width;
      else Check(Selected_Width<Wide_Selection,"Selection-only geometry did not change"); end if;
    end;
    Started:=Ada.Real_Time.Clock;
    Renderer.draw_batch(Batch,0);
    if I>Warmup then Values(I-Warmup):=Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Started); end if;
  end loop;
  Verify; Previous_Hash:=Hash;
  Renderer.draw_batch(Batch,0); Verify;
  Check(Hash=Previous_Hash,"Stable Editor snapshot changed pixels");
  Ada.Text_IO.Put_Line("LAST_RESTAGE_ADMISSION," & TE.Viewport_Status'Image(Last_Admission));
  Ada.Text_IO.Put_Line("PEAK_LINES," & Natural'Image(Peak_Lines));
  Ada.Text_IO.Put_Line("PEAK_PARAGRAPHS," & Natural'Image(Peak_Paragraphs));
  Ada.Text_IO.Put_Line("PEAK_STAGED_BYTES," & Document.Offset'Image(Peak_Staged));
  Ada.Text_IO.Put_Line("FIRST_VIEWPORT_SECONDS," & Duration'Image(First_Viewport));
  Check(Expected_Revision=Document.INITIAL_REVISION+128,"Edit count mismatch");
  Cleanup;
  Ada.Text_IO.Put_Line("COLD_CREATE_SECONDS," & Duration'Image(Cold_Create));
  Ada.Text_IO.Put_Line("PIXEL_HASH," & Interfaces.Unsigned_64'Image(Hash));
  Ada.Text_IO.Put_Line("INK_PIXELS," & Natural'Image(Ink));
  for I in Values'Range loop
    Ada.Text_IO.Put_Line("COMMIT_SECONDS," & Positive'Image(I) & "," & Duration'Image(Committing(I)));
    Ada.Text_IO.Put_Line("PUBLICATION_SECONDS," & Positive'Image(I) & "," & Duration'Image(Arranging(I)));
    Ada.Text_IO.Put_Line("SNAPSHOT_SECONDS," & Positive'Image(I) & "," & Duration'Image(Snapshotting(I)));
    Ada.Text_IO.Put_Line("SAMPLE_SECONDS," & Positive'Image(I) & "," & Duration'Image(Values(I)));
  end loop;
  Ada.Text_IO.Put_Line("CLEANUP,OK");
exception
  when Primary : others =>
    declare Saved : Ada.Exceptions.Exception_Occurrence;
    begin
      Ada.Exceptions.Save_Occurrence(Saved, Primary);
      if not Cleanup_Attempted then
        begin Cleanup;
        exception
          when Secondary : others =>
            Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
              "CLEANUP_FAILURE," & Ada.Exceptions.Exception_Information(Secondary));
        end;
      end if;
      Ada.Exceptions.Reraise_Occurrence(Saved);
    end;
end Cpu_Input_Probe;

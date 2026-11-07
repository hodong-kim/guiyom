-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- Explicit CPU component baseline; see tests/performance/README.md.
with Ada.Command_Line;
with Guiyom.Text_Document;
with Guiyom.Widget.Text_Editor;
with Guiyom.Widget.Text_Editor.Tester;
with Guiyom.Widget;
with Guiyom.Widget.Tester;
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
with Guiyom.Text_Layout_Factory;
with Interfaces;
with System.Address_To_Access_Conversions;

procedure Cpu_Editor_Probe is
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
  Root, Pending_Editor : Guiyom.Widget.Widget_Access := null;
  Line_Bytes : constant Document.Offset := Document.Offset'Value(Ada.Command_Line.Argument(2));
  Request_Gen, Published_Gen : Interfaces.Unsigned_64;
  First_Line, Staged, Expected : Document.Offset;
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
  Text_Factory : Guiyom.Text_Layout_Factory.Factory_Access;
  Renderer : Guiyom.Renderer.Renderer_Access := null;

  Resource : Guiyom.Render_Resources.Paragraph_Reference;
  Batch : Commands.Batch;
  Ready : Boolean := False;
  Cleanup_Attempted : Boolean := False;
  Started : Ada.Real_Time.Time;
  type Timings is array (Positive range <>) of Duration;
  Values, Arranging, Snapshotting : Timings(1 .. Samples);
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
    if Root /= null then Guiyom.Widget.destroy(Root); end if;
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
    Check(View_Status=TE.Presented and then Request_Gen=Published_Gen and then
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
begin
  Check(Line_Bytes>0 and then Line_Bytes<1000,"Invalid line bytes");
  Started := Ada.Real_Time.Clock;
  Okay(Fixture.initialize(Owner)); Ready := True;
  Okay(Guiyom.Rendering_Profile.acquire(Fixture.get_profile(Owner).all, Lease));
  Factory := Guiyom.Renderer_Factory.from_provider
    (Guiyom.Rendering_Profile.get_graphics_provider(Lease));
  Text_Factory := Guiyom.Text_Layout_Factory.from_provider
    (Guiyom.Rendering_Profile.get_text_layout_provider(Lease));
  Okay(Factory.create_renderer(Width, Height, Renderer));
  Cold_Create := Ada.Real_Time.To_Duration(Ada.Real_Time.Clock - Started);

  Document.open_posix(Context,Ada.Command_Line.Argument(1),Document_Status);
  Check(Document_Status=Document.Success,"Document open failed");
  Document.acquire_hold(Context,Hold,Document_Status);
  Check(Document_Status=Document.Success,"Document hold failed");
  Root := Guiyom.Widget.Tester.create_root_endpoint_probe;
  Root.bind_text_layout_factory(Text_Factory);
  Editor:=TE.create(Context,Text_Factory);
  Pending_Editor:=Guiyom.Widget.Widget_Access(Editor);
  Root.add_child(Pending_Editor); Pending_Editor:=null;
  Editor.arrange((0,0,Guiyom.Extent(Width),Guiyom.Extent(Height)));
  Started:=Ada.Real_Time.Clock;
  Editor.set_viewport_anchor(0,0,View_Status);
  First_Viewport:=Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Started);
  Observe(0);
  for I in 1 .. Samples+Warmup loop
    Commands.clear(Batch);
    Batch.commands.append(Commands.Command'(action=>Commands.Clear,clear_color=>Guiyom.COLOR_WHITE));
    Expected:=Document.Offset(I mod 121)*Line_Bytes;
    Started:=Ada.Real_Time.Clock;
    Editor.set_viewport_anchor(Expected,0,View_Status);
    if I>Warmup then Arranging(I-Warmup):=Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Started); end if;
    Observe(Expected);
    Started:=Ada.Real_Time.Clock;
    Editor.draw(Batch);
    if I>Warmup then Snapshotting(I-Warmup):=Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Started); end if;
    Started:=Ada.Real_Time.Clock;
    Renderer.draw_batch(Batch,0);
    if I>Warmup then Values(I-Warmup):=Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Started); end if;
  end loop;
  Verify; Previous_Hash:=Hash;
  Renderer.draw_batch(Batch,0); Verify;
  Check(Hash=Previous_Hash,"Stable Editor snapshot changed pixels");
  Commands.clear(Batch);
  Expected:=Document.extent(Hold)-2*Line_Bytes;
  Editor.set_viewport_anchor(Expected,0,View_Status); Observe(Expected);
  Editor.set_viewport_anchor(0,0,View_Status); Observe(0);
  Ada.Text_IO.Put_Line("PEAK_LINES," & Natural'Image(Peak_Lines));
  Ada.Text_IO.Put_Line("PEAK_PARAGRAPHS," & Natural'Image(Peak_Paragraphs));
  Ada.Text_IO.Put_Line("PEAK_STAGED_BYTES," & Document.Offset'Image(Peak_Staged));
  Ada.Text_IO.Put_Line("FIRST_VIEWPORT_SECONDS," & Duration'Image(First_Viewport));
  Cleanup;
  Ada.Text_IO.Put_Line("COLD_CREATE_SECONDS," & Duration'Image(Cold_Create));
  Ada.Text_IO.Put_Line("PIXEL_HASH," & Interfaces.Unsigned_64'Image(Hash));
  Ada.Text_IO.Put_Line("INK_PIXELS," & Natural'Image(Ink));
  for I in Values'Range loop
    Ada.Text_IO.Put_Line("ARRANGE_SECONDS," & Positive'Image(I) & "," & Duration'Image(Arranging(I)));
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
end Cpu_Editor_Probe;

-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- Explicit CPU component baseline; see tests/performance/README.md.
with Ada.Command_Line;
with Cpu_List_Adapter;
with Guiyom.Widget;
with Guiyom.Widget.Tester;
with Guiyom.Widget.List_View;
with Guiyom.Widget.Scroll;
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

procedure Cpu_List_Probe is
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
  Stats : aliased Cpu_List_Adapter.Counts;
  Model : aliased Cpu_List_Adapter.Adapter :=
    (count => Positive'Value(Ada.Command_Line.Argument(1)),
     stats => Stats'unchecked_access);
  Root, Pending_List : Guiyom.Widget.Widget_Access := null;
  List : Guiyom.Widget.List_View.List_View_Access;
  Scroll : Guiyom.Widget.Scroll.Context_Access;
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
    if Pending_List /= null then
      if Pending_List.get_parent = null then Guiyom.Widget.destroy(Pending_List);
      else Pending_List := null; end if;
    end if;
    if Root /= null then Guiyom.Widget.destroy(Root); end if;
    Check(Stats.references=0 and then Stats.live=0 and then Stats.created=Stats.released,
          "List/adapter ownership did not settle");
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
    Check(Data(Width-1) = 16#FFFF_FFFF#, "Expected untouched white right edge");
    Hash := 16#CBF29CE484222325#;
    Ink := 0;
    for Pixel of Data.all loop
      Hash := (Hash xor Interfaces.Unsigned_64(Pixel)) * 16#100000001B3#;
      if Pixel /= 16#FFFF_FFFF# then Ink := Ink + 1; end if;
    end loop;
    Check(Ink > 0, "Missing/unexpected scene ink");

  end Verify;
begin
  Check(Model.count>=1000 and then Model.count<=1_000_000,"Model count outside experiment");
  Started := Ada.Real_Time.Clock;
  Okay(Fixture.initialize(Owner)); Ready := True;
  Okay(Guiyom.Rendering_Profile.acquire(Fixture.get_profile(Owner).all, Lease));
  Factory := Guiyom.Renderer_Factory.from_provider
    (Guiyom.Rendering_Profile.get_graphics_provider(Lease));
  Text_Factory := Guiyom.Text_Layout_Factory.from_provider
    (Guiyom.Rendering_Profile.get_text_layout_provider(Lease));
  Okay(Factory.create_renderer(Width, Height, Renderer));
  Cold_Create := Ada.Real_Time.To_Duration(Ada.Real_Time.Clock - Started);

  Root := Guiyom.Widget.Tester.create_root_endpoint_probe;
  Root.bind_text_layout_factory(Text_Factory);
  List := Guiyom.Widget.List_View.create(Model'unchecked_access);
  Pending_List := Guiyom.Widget.Widget_Access(List);
  Root.add_child(Pending_List); Pending_List := null;
  Scroll := List.get_vertical_scroll_context;
  List.measure((horizontal=>(minimum=>0,maximum=>Guiyom.finite_limit(640)),
                vertical=>(minimum=>0,maximum=>Guiyom.finite_limit(480))));
  List.arrange((0,0,640,480));
  for I in 1 .. Samples+Warmup loop
    Commands.clear(Batch);
    Batch.commands.append(Commands.Command'(action=>Commands.Clear,clear_color=>Guiyom.COLOR_WHITE));
    Stats.frame_binds:=0;
    Started:=Ada.Real_Time.Clock;
    Scroll.set_offset(Guiyom.Coord((I mod 121)*40));
    List.arrange((0,0,640,480));
    if I>Warmup then Arranging(I-Warmup):=Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Started); end if;
    Check(Stats.first_bound=I mod 121+1 and then Stats.last_bound=I mod 121+14,
          "Viewport binding did not follow intended scroll offset");
    Check(Stats.frame_binds=14 and then Stats.created=14,"Visible pool work changed");
    Started:=Ada.Real_Time.Clock;
    List.draw(Batch);
    if I>Warmup then Snapshotting(I-Warmup):=Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Started); end if;
    Started:=Ada.Real_Time.Clock;
    Renderer.draw_batch(Batch,0);
    if I>Warmup then Values(I-Warmup):=Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Started); end if;
  end loop;
  Verify; Previous_Hash:=Hash;
  Renderer.draw_batch(Batch,0); Verify;
  Check(Hash=Previous_Hash,"Stable List snapshot changed pixels");
  Check(List.get_selected_index=0,"Benchmark changed selection");
  Commands.clear(Batch);
  Stats.frame_binds:=0;
  Scroll.set_offset(Guiyom.Coord((Model.count-12)*40));
  List.arrange((0,0,640,480));
  Check(Stats.first_bound=Model.count-11 and then Stats.last_bound=Model.count,
        "Near-tail viewport did not reach final model item");
  Scroll.set_offset(0); List.arrange((0,0,640,480));
  Check(Scroll.get_offset=0,"Scroll did not return");
  Ada.Text_IO.Put_Line("ROWS_CREATED," & Natural'Image(Stats.created));
  Ada.Text_IO.Put_Line("ROWS_PEAK," & Natural'Image(Stats.peak));
  Ada.Text_IO.Put_Line("BINDS," & Natural'Image(Stats.binds));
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
end Cpu_List_Probe;

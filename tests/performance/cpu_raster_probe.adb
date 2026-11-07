-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- Explicit CPU component baseline; see tests/performance/README.md.
with Ada.Command_Line;
with Ada.Text_IO;
with Ada.Real_Time;
with Ada.Exceptions;
with Clair.Status;
with Guiyom;
with Guiyom.Fonts;
with Guiyom.Renderer;
with Guiyom.Renderer_Factory;
with Guiyom.Render_Commands;
with Guiyom.Render_Resources;
with Guiyom.Rendering_Profile;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Text_Layout;
with Guiyom.Text_Layout_Factory;
with Interfaces;
with System.Address_To_Access_Conversions;

procedure Cpu_Raster_Probe is
  use type Clair.Status.Code;
  use type Guiyom.Coord;
  use type Ada.Real_Time.Time;
  use type Guiyom.Renderer.Renderer_Access;
  use type Guiyom.Renderer.Render_Target_Generation;
  use type Guiyom.Text_Layout.Layout_Access;
  use type Interfaces.Unsigned_32;
  use type Interfaces.Unsigned_64;
  package Commands renames Guiyom.Render_Commands;
  package Fixture renames Guiyom.Rendering_Profile.Skia.Test_Fixture;
  function Admitted_Argument(Index, Maximum : Positive) return Positive is
    Value : constant Positive := Positive'Value(Ada.Command_Line.Argument(Index));
  begin
    if Value > Maximum then raise Constraint_Error with "Probe extent limit"; end if;
    return Value;
  end Admitted_Argument;
  Width : constant Positive := Admitted_Argument(1, 3840);
  Height : constant Positive := Admitted_Argument(2, 2160);
  Scale : constant Positive := Admitted_Argument(3, 2);
  Scene : constant String := Ada.Command_Line.Argument(4);
  Samples : constant := 240;
  Warmup : constant := 16;
  type Pixel_Buffer is array (0 .. Width * Height - 1) of Interfaces.Unsigned_32;
  package Pixels is new System.Address_To_Access_Conversions(Pixel_Buffer);
  Owner : Fixture.Context;
  Lease : Guiyom.Rendering_Profile.Profile_Lease;
  Factory : Guiyom.Renderer_Factory.Factory_Access;
  Text_Factory : Guiyom.Text_Layout_Factory.Factory_Access;
  Renderer : Guiyom.Renderer.Renderer_Access := null;
  Layout : Guiyom.Text_Layout.Layout_Access := null;
  Resource : Guiyom.Render_Resources.Paragraph_Reference;
  Batch : Commands.Batch;
  Ready : Boolean := False;
  Cleanup_Attempted : Boolean := False;
  Started : Ada.Real_Time.Time;
  type Timings is array (Positive range <>) of Duration;
  Values : Timings(1 .. Samples);
  Cold_Create, First_Draw, Shape : Duration := 0.0;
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
    if Layout /= null then Okay(Text_Factory.destroy_layout(Layout)); end if;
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
    Check(Data(0) = 16#FFFF_FFFF#, "Expected untouched white corner");
    Hash := 16#CBF29CE484222325#;
    Ink := 0;
    for Pixel of Data.all loop
      Hash := (Hash xor Interfaces.Unsigned_64(Pixel)) * 16#100000001B3#;
      if Pixel /= 16#FFFF_FFFF# then Ink := Ink + 1; end if;
    end loop;
    Check((if Scene = "clear" then Ink = 0 else Ink > 0), "Missing/unexpected scene ink");
    if Scene = "rectangles" then
      Check(Data((20 * Scale) * Width + 24 * Scale) = 16#FF33_6699#,
            "Expected opaque rectangle interior");
    end if;
  end Verify;
begin
  Check(Width <= 3840 and then Height <= 2160 and then Scale <= 2,
        "Probe extent exceeds admitted experiment");
  Check(Scene = "clear" or else Scene = "rectangles" or else Scene = "text",
        "Unknown scene");
  Started := Ada.Real_Time.Clock;
  Okay(Fixture.initialize(Owner)); Ready := True;
  Okay(Guiyom.Rendering_Profile.acquire(Fixture.get_profile(Owner).all, Lease));
  Factory := Guiyom.Renderer_Factory.from_provider
    (Guiyom.Rendering_Profile.get_graphics_provider(Lease));
  Text_Factory := Guiyom.Text_Layout_Factory.from_provider
    (Guiyom.Rendering_Profile.get_text_layout_provider(Lease));
  Okay(Factory.create_renderer(Width, Height, Renderer));
  Cold_Create := Ada.Real_Time.To_Duration(Ada.Real_Time.Clock - Started);
  Batch.commands.append(Commands.Command'(action => Commands.Clear,
                                         clear_color => Guiyom.COLOR_WHITE));
  Batch.commands.append(Commands.Command'(action => Commands.Scale,
    scales => (display_scale => (Interfaces.Integer_64(Scale), 1), text_scale_factor => (1, 1),
               font_scale => (Interfaces.Integer_64(Scale), 1))));
  if Scene = "rectangles" then
    for I in 0 .. 255 loop
      Batch.commands.append(Commands.Command'(action => Commands.Round_Rect,
        rrx => Guiyom.Coord(16 + (I mod 16) * 64),
        rry => Guiyom.Coord(16 + (I / 16) * 32), rrw => 48, rrh => 20,
        rr_radius => 4, rr_fill_color => (51, 102, 153, 255),
        rr_border_color => Guiyom.COLOR_TRANSPARENT, rr_border_width => 0));
    end loop;
  elsif Scene = "text" then
    Started := Ada.Real_Time.Clock;
    Okay(Text_Factory.create_layout(Layout));
    Layout.set_text("Guiyom raster baseline: office ffi AV");
    Layout.set_font_description(Guiyom.Fonts.create_description("DejaVu Sans", 14));
    Layout.set_text_color(Guiyom.COLOR_BLACK);
    Layout.set_wrap_mode(Guiyom.Text_Layout.None);
    Layout.set_max_width(-1);
    declare Extents : constant Guiyom.Text_Layout.Extents := Layout.get_extents;
    begin Check(Extents.width > 0, "Text layout is empty"); end;
    Shape := Ada.Real_Time.To_Duration(Ada.Real_Time.Clock - Started);
    for I in 0 .. 99 loop
      Layout.retain_paragraph_resource(Resource);
      Commands.append_draw_paragraph(Batch, Resource,
        Guiyom.Coord(16 + (I mod 4) * 280), Guiyom.Coord(16 + (I / 4) * 20));
    end loop;
  end if;
  Started := Ada.Real_Time.Clock;
  Renderer.draw_batch(Batch, 0);
  First_Draw := Ada.Real_Time.To_Duration(Ada.Real_Time.Clock - Started);
  Verify; Previous_Hash := Hash;
  for I in 1 .. Warmup loop
    Renderer.draw_batch(Batch, 0);
  end loop;
  for I in Values'Range loop
    Started := Ada.Real_Time.Clock;
    Renderer.draw_batch(Batch, 0);
    Values(I) := Ada.Real_Time.To_Duration(Ada.Real_Time.Clock - Started);
  end loop;
  Verify;
  Check(Hash = Previous_Hash, "Steady raster differs from first validated frame");
  Cleanup;
  Ada.Text_IO.Put_Line("COLD_CREATE_SECONDS," & Duration'Image(Cold_Create));
  Ada.Text_IO.Put_Line("FIRST_RASTER_SECONDS," & Duration'Image(First_Draw));
  Ada.Text_IO.Put_Line("LAYOUT_SECONDS," & Duration'Image(Shape));
  Ada.Text_IO.Put_Line("PIXEL_HASH," & Interfaces.Unsigned_64'Image(Hash));
  Ada.Text_IO.Put_Line("INK_PIXELS," & Natural'Image(Ink));
  for I in Values'Range loop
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
end Cpu_Raster_Probe;

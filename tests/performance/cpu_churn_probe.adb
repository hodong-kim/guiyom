-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- Window observations plus a separate raster component; no native present.
with Ada.Exceptions;
with Ada.Real_Time;
with Ada.Text_IO;
with Clair.Status;
with Cpu_List_Adapter;
with Guiyom;
with Guiyom.Events;
with Guiyom.Protocol.Window_Control;
with Guiyom.Render_Commands;
with Guiyom.Renderer;
with Guiyom.Renderer_Factory;
with Guiyom.Rendering_Profile;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Theme;
with Guiyom.Theme.Guiyom;
with Guiyom.Widget;
with Guiyom.Widget.List_View;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with Interfaces;
with System.Address_To_Access_Conversions;

procedure Cpu_Churn_Probe is
   use type Clair.Status.Code;
   use type Ada.Real_Time.Time;
   use type Guiyom.Coord;
   use type Guiyom.Frame_Index;
   use type Guiyom.Size;
   use type Guiyom.Physical_Size;
   use type Guiyom.Rational_Scale;
   use type Guiyom.Theme.Definition;
   use type Guiyom.Renderer.Renderer_Access;
   use type Guiyom.Renderer.Render_Target_Generation;
   use type Guiyom.Widget.Widget_Access;
   use type Interfaces.Unsigned_32;
   use type Interfaces.Unsigned_64;
   package Commands renames Guiyom.Render_Commands;
   package Fixture renames Guiyom.Rendering_Profile.Skia.Test_Fixture;
   package WT renames Guiyom.Widget.Window.Tester;
   type Scenario is record
      W,H,PW,PH : Positive;
      Display,Text : Guiyom.Rational_Scale;
      Dark : Boolean;
   end record;
   Cases : constant array (1..8) of Scenario :=
     [(640,480,640,480,(1,1),(1,1),False),
      (801,601,1002,752,(5,4),(1,1),False),
      (1920,1080,3840,2160,(2,1),(1,1),False),
      (640,480,640,480,(1,1),(1,1),True),
      (801,601,1002,752,(5,4),(1,1),True),
      (1920,1080,3840,2160,(2,1),(1,1),True),
      (640,480,640,480,(1,1),(5,4),True),
      (640,480,640,480,(1,1),(5,4),False)];
   Samples : constant := 240;
   Warmup : constant := 16;
   type Series is array (1..Samples) of Duration;
   Transitions, Snapshots, Resizes, Rasters : Series;
   type Hashes is array (Cases'Range) of Interfaces.Unsigned_64;
   Expected_Hashes : Hashes := [others=>0];
   Hash : Interfaces.Unsigned_64;
   type Pixel_Buffer is array (0..3840*2160-1) of Interfaces.Unsigned_32;
   package Pixels is new System.Address_To_Access_Conversions(Pixel_Buffer);
   Owner : Fixture.Context;
   Profile : Guiyom.Rendering_Profile.Profile_Lease;
   Factory : Guiyom.Renderer_Factory.Factory_Access;
   Renderer : Guiyom.Renderer.Renderer_Access := null;
   Session : aliased Guiyom.Session.Context;
   Window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
   Stats : aliased Cpu_List_Adapter.Counts;
   Model : aliased Cpu_List_Adapter.Adapter :=
     (count=>1_000_000,stats=>Stats'Unchecked_Access);
   List : Guiyom.Widget.List_View.List_View_Access;
   Pending : Guiyom.Widget.Widget_Access := null;
   Owner_Live,Session_Live,Cleanup_Attempted : Boolean := False;
   Batch : Commands.Batch;
   Theme : Guiyom.Theme.Definition;
   Sequence : Guiyom.Window_Surface_Observation_Sequence := 0;
   Slot : Guiyom.Frame_Index;
   Before_Widths,Before_Heights : array (Guiyom.Frame_Index) of Integer;
   Before_Slot_Generations : array (Guiyom.Frame_Index) of Guiyom.Renderer.Render_Target_Generation;
   Previous_Width : Positive := 640;
   Previous_Height : Positive := 480;
   Before_Generation : Guiyom.Renderer.Render_Target_Generation;
   Configuration : Guiyom.Protocol.Window_Control.Surface_Configuration;
   Started : Ada.Real_Time.Time;

   procedure Check(Condition:Boolean;Message:String) is
   begin if not Condition then raise Program_Error with Message; end if; end Check;
   procedure Okay(Status:Clair.Status.Code) is
   begin Check(Status=Clair.Status.OK,"Provider operation failed");end Okay;
   procedure Cleanup is
   begin
      Check(not Cleanup_Attempted,"Cleanup must not be retried");
      Cleanup_Attempted:=True;
      Commands.clear(Batch);
      if Pending/=null then
         if Pending.get_parent=null then Guiyom.Widget.destroy(Pending);
         else Pending:=null;end if;
      end if;
      if not Window.is_null then Guiyom.Widget.Window.destroy(Window);end if;
      if Session_Live then
         Guiyom.Session.Reference_Runtime_Fixture.finalize(Session);
         Session_Live:=False;
      end if;
      Check(Stats.references=0 and then Stats.live=0 and then Stats.created=Stats.released,
            "List ownership did not settle");
      if Renderer/=null then Okay(Factory.destroy_renderer(Renderer));end if;
      if Guiyom.Rendering_Profile.is_active(Profile) then
         Okay(Guiyom.Rendering_Profile.release(Profile));
      end if;
      if Owner_Live then Okay(Fixture.finalize(Owner));Owner_Live:=False;end if;
      Check(Fixture.is_empty(Owner),"Profile did not settle empty");
   end Cleanup;
   procedure Change(C:Scenario) is
      Event : aliased Guiyom.Events.Event :=
        (kind=>Guiyom.Events.Window_Resize,
         resize=>(observation=>(
          sequence=>Sequence,
          display_scale_numerator=>Interfaces.Integer_32(C.Display.numerator),
          display_scale_denominator=>Interfaces.Integer_32(C.Display.denominator),
          text_scale_factor_numerator=>Interfaces.Integer_32(C.Text.numerator),
          text_scale_factor_denominator=>Interfaces.Integer_32(C.Text.denominator),
          logical_extent_available=>True,logical_width=>Interfaces.Integer_64(C.W),
          logical_height=>Interfaces.Integer_64(C.H),
          physical_extent_available=>True,physical_width=>Interfaces.Integer_64(C.PW),
          physical_height=>Interfaces.Integer_64(C.PH),
          presentation_available=>True,applied_size_control_revision=>0)),others=><>);
   begin
      Theme:=(if C.Dark then Guiyom.Theme.Guiyom.dark else Guiyom.Theme.Guiyom.light);
      Window.set_theme(Theme);
      WT.dispatch_event_for_test(Window,Guiyom.Events.Window_Resize,Event'Access);
      WT.resolve_pending_layout_for_test(Window,(Guiyom.Extent(C.W),Guiyom.Extent(C.H)));
   end Change;
   procedure Observe(C:Scenario) is
   begin
      WT.capture_surface_configuration_for_test(Window,Configuration);
      Check(Configuration.logical_client_size.present and then
            Configuration.physical_render_size.present,"Window extents unavailable");
      Check(Configuration.logical_client_size.value=(Guiyom.Extent(C.W),Guiyom.Extent(C.H)),
            "Window lost logical extent");
      Check(Configuration.physical_render_size.value=
              (Guiyom.Physical_Extent(C.PW),Guiyom.Physical_Extent(C.PH)),
            "Window lost explicit physical extent");
      Check(List.get_scales.display_scale=C.Display and then
            List.get_scales.text_scale_factor=C.Text and then List.get_theme=Theme,
            "Inherited scales/theme mismatch");
      Check(List.get_width=Guiyom.Extent(C.W) and then List.get_height=Guiyom.Extent(C.H),
            "Logical List allocation mismatch");
      Check(Stats.first_bound=1 and then Stats.last_bound=C.H/40+2
            and then Stats.created<=29 and then List.get_selected_index=0,
            "Visible row bound or retained selection changed");
   end Observe;
   procedure Verify(C:Scenario;Case_Index:Positive) is
      Data : constant Pixels.Object_Pointer:=Pixels.To_Pointer(Renderer.get_pixels(Slot));
      Color : constant Guiyom.Color_RGBA:=Theme.palette.background;
      Background : constant Interfaces.Unsigned_32 :=
         Interfaces.Unsigned_32(Color.alpha)*16#1000000#
         +Interfaces.Unsigned_32(Color.red)*16#10000#
         +Interfaces.Unsigned_32(Color.green)*16#100#
         +Interfaces.Unsigned_32(Color.blue);
      Ink : Natural:=0;
   begin
      Check(Renderer.frame_target_generation(Slot)=Renderer.current_target_generation
        and then Renderer.get_buffer_width(Slot)=C.PW
        and then Renderer.get_buffer_height(Slot)=C.PH,"Raster target did not complete");
      Check(Data(C.PW-1)=Background,"Expected clear-color right corner");
      Hash:=16#CBF29CE484222325#;
      for I in 0..C.PW*C.PH-1 loop
         Hash:=(Hash xor Interfaces.Unsigned_64(Data(I)))*16#100000001B3#;
         if Data(I)/=Background then Ink:=Ink+1;end if;
      end loop;
      Check(Ink>0,"Missing text output");
      if Expected_Hashes(Case_Index)=0 then Expected_Hashes(Case_Index):=Hash;
      else Check(Expected_Hashes(Case_Index)=Hash,"Same state did not reproduce pixels");end if;
   end Verify;
begin
   Okay(Fixture.initialize(Owner));Owner_Live:=True;
   Okay(Guiyom.Rendering_Profile.acquire(Fixture.get_profile(Owner).all,Profile));
   Factory:=Guiyom.Renderer_Factory.from_provider
     (Guiyom.Rendering_Profile.get_graphics_provider(Profile));
   Okay(Factory.create_renderer(640,480,Renderer));
   Guiyom.Session.Reference_Runtime_Fixture.initialize(Session);Session_Live:=True;
   Window:=Guiyom.Widget.Window.create(context=>Session'Unchecked_Access,
      initial_client_size=>(640,480),title=>"CPU state churn baseline");
   List:=Guiyom.Widget.List_View.create(Model'Unchecked_Access);
   Pending:=Guiyom.Widget.Widget_Access(List);Window.add_child(Pending);Pending:=null;
   for I in 1..Samples+Warmup loop
      declare
         Case_Index : constant Positive:=(I-1) mod Cases'Length+1;
         C : constant Scenario:=Cases(Case_Index);
      begin
         Commands.clear(Batch);
         Sequence:=Guiyom.Window_Surface_Observation_Sequence'Succ(Sequence);
         Started:=Ada.Real_Time.Clock;
         Change(C);
         if I>Warmup then Transitions(I-Warmup):=
           Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Started);end if;
         Observe(C);
         Batch.commands.append(Commands.Command'(action=>Commands.Clear,
           clear_color=>Theme.palette.background));
         Batch.commands.append(Commands.Command'(action=>Commands.Scale,scales=>List.get_scales));
         Started:=Ada.Real_Time.Clock;
         List.draw(Batch);
         if I>Warmup then Snapshots(I-Warmup):=
           Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Started);end if;
         for Index in Guiyom.Frame_Index loop
            Before_Widths(Index):=Renderer.get_buffer_width(Index);
            Before_Heights(Index):=Renderer.get_buffer_height(Index);
            Before_Slot_Generations(Index):=Renderer.frame_target_generation(Index);
         end loop;
         Before_Generation:=Renderer.current_target_generation;
         Started:=Ada.Real_Time.Clock;
         Renderer.resize_target_if_needed(C.PW,C.PH);
         if I>Warmup then Resizes(I-Warmup):=
           Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Started);end if;
         Check((if C.PW/=Previous_Width or else C.PH/=Previous_Height then
                  Renderer.current_target_generation/=Before_Generation
                else Renderer.current_target_generation=Before_Generation),
               "Resize generation transition mismatch");
         for Index in Guiyom.Frame_Index loop
            Check(Renderer.get_buffer_width(Index)=Before_Widths(Index) and then
                  Renderer.get_buffer_height(Index)=Before_Heights(Index) and then
                  Renderer.frame_target_generation(Index)=Before_Slot_Generations(Index),
                  "Resize retired an old slot before reuse");
         end loop;
         Previous_Width:=C.PW;Previous_Height:=C.PH;
         Slot:=Guiyom.Frame_Index((I*3+I/8) mod 4);
         Started:=Ada.Real_Time.Clock;
         Renderer.draw_batch(Batch,Slot);
         if I>Warmup then Rasters(I-Warmup):=
           Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Started);end if;
         for Index in Guiyom.Frame_Index loop
            if Index /= Slot then
               Check(Renderer.get_buffer_width(Index)=Before_Widths(Index) and then
                     Renderer.get_buffer_height(Index)=Before_Heights(Index) and then
                  Renderer.frame_target_generation(Index)=Before_Slot_Generations(Index),
                     "Drawing one slot changed another slot's storage");
            end if;
         end loop;
         Verify(C,Case_Index);
      end;
   end loop;
   Check(Expected_Hashes(1)/=Expected_Hashes(4) and then
         Expected_Hashes(2)/=Expected_Hashes(5) and then
         Expected_Hashes(3)/=Expected_Hashes(6) and then
         Expected_Hashes(4)/=Expected_Hashes(7) and then
         Expected_Hashes(1)/=Expected_Hashes(8),"Theme/text scale did not change pixels");
   Ada.Text_IO.Put_Line("ROWS_CREATED," & Stats.created'Image);
   Ada.Text_IO.Put_Line("ROWS_PEAK," & Stats.peak'Image);
   Cleanup;
   for Index in Cases'Range loop
      Ada.Text_IO.Put_Line("STATE," & Index'Image & "," & Cases(Index).W'Image
        & "," & Cases(Index).H'Image & "," & Cases(Index).PW'Image & "," & Cases(Index).PH'Image
        & "," & Cases(Index).Display.numerator'Image & "," & Cases(Index).Display.denominator'Image
        & "," & Cases(Index).Text.numerator'Image & "," & Cases(Index).Text.denominator'Image
        & "," & Cases(Index).Dark'Image);
      Ada.Text_IO.Put_Line("STATE_HASH," & Index'Image & "," & Expected_Hashes(Index)'Image);
   end loop;
   for I in 1..Samples loop
      Ada.Text_IO.Put_Line("TRANSITION_SECONDS," & I'Image & "," & Transitions(I)'Image);
      Ada.Text_IO.Put_Line("SNAPSHOT_SECONDS," & I'Image & "," & Snapshots(I)'Image);
      Ada.Text_IO.Put_Line("RESIZE_SECONDS," & I'Image & "," & Resizes(I)'Image);
      Ada.Text_IO.Put_Line("SAMPLE_SECONDS," & I'Image & "," & Rasters(I)'Image);
   end loop;
   Ada.Text_IO.Put_Line("CLEANUP,OK");
exception
   when E:others=>
      declare Saved:Ada.Exceptions.Exception_Occurrence;
      begin
         Ada.Exceptions.Save_Occurrence(Saved,E);
         if not Cleanup_Attempted then
            begin Cleanup;
            exception when C:others=>Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
              "CLEANUP_FAILURE," & Ada.Exceptions.Exception_Information(C));end;
         end if;
         Ada.Exceptions.Reraise_Occurrence(Saved);
      end;
end Cpu_Churn_Probe;

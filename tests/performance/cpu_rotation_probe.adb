-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- Explicit CPU component baseline; see tests/performance/README.md.
with Ada.Text_IO;
with Ada.Real_Time;
with Ada.Exceptions;
with Ada.Command_Line;
with Clair.Status;
with Guiyom;
with Guiyom.Fonts;
with Guiyom.Text_Layout;
with Guiyom.Text_Layout.Skia;
with Guiyom.Text_Layout.Skia.Tester;
with Guiyom.Text_Layout_Provider;
with Guiyom.Text_Layout_Factory;
with Guiyom.Render_Resources;
with Guiyom.Rendering_Profile;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
procedure Cpu_Rotation_Probe is
 use type Clair.Status.Code;
 use type Ada.Real_Time.Time;
 use type Guiyom.Coord;
 use type Guiyom.Text_Layout.Layout_Access;
 package Fixture renames Guiyom.Rendering_Profile.Skia.Test_Fixture;
 Base : Fixture.Context;
 Lease : Guiyom.Rendering_Profile.Profile_Lease;
 Owner : Guiyom.Text_Layout.Skia.Provider_Owner;
 Provider : Guiyom.Text_Layout_Provider.Provider_Access;
 Factory : Guiyom.Text_Layout_Factory.Factory_Access;
 Layout : Guiyom.Text_Layout.Layout_Access := null;
 Retained : Guiyom.Render_Resources.Paragraph_Reference;
 Pin : constant Boolean := Ada.Command_Line.Argument(1) = "pin";
 Base_Live, Owner_Live, Acquired, Cleanup_Attempted : Boolean := False;
 type Values is array(1..3073) of Duration;
 Create_T, Compute_T, Destroy_T, Release_T : Values := [others=>0.0];
 type Counts is array(1..3073) of Natural;
 Before_Count, After_Count : Counts;
 Started : Ada.Real_Time.Time;
 procedure Okay(S : Clair.Status.Code) is
 begin if S /= Clair.Status.OK then raise Program_Error with "Provider failure"; end if; end;
 procedure Check(B : Boolean) is
 begin if not B then raise Program_Error with "Oracle failure"; end if; end;
 procedure Cleanup is
 begin
  Cleanup_Attempted:=True;
  Guiyom.Render_Resources.clear(Retained);
  if Layout/=null then Okay(Factory.destroy_layout(Layout)); end if;
  if Acquired then Okay(Provider.release); Acquired:=False; end if;
  if Owner_Live then Okay(Guiyom.Text_Layout.Skia.destroy_provider(Owner)); Owner_Live:=False; end if;
  Okay(Guiyom.Rendering_Profile.release(Lease));
  if Base_Live then Okay(Fixture.finalize(Base)); Base_Live:=False; Check(Fixture.is_empty(Base)); end if;
 end;
begin
 Check(Ada.Command_Line.Argument(1)="pin" or else Ada.Command_Line.Argument(1)="unpinned");
 Okay(Fixture.initialize(Base)); Base_Live:=True;
 Okay(Guiyom.Rendering_Profile.acquire(Fixture.get_profile(Base).all,Lease));
 Okay(Guiyom.Text_Layout.Skia.create_provider(Owner)); Owner_Live:=True;
 Provider:=Guiyom.Text_Layout.Skia.get_provider(Owner);
 Okay(Provider.acquire); Acquired:=True;
 Factory:=Guiyom.Text_Layout_Factory.from_provider(Provider);
 for I in Values'Range loop
  Before_Count(I):=Guiyom.Text_Layout.Skia.Tester.cached_attempts(Owner);
  Started:=Ada.Real_Time.Clock;
  Okay(Factory.create_layout(Layout));
  Create_T(I):=Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Started);
  Layout.set_text("Item" & Positive'Image(I) & " - Guiyom scrolling baseline");
  Layout.set_font_description(Guiyom.Fonts.create_description(Ada.Command_Line.Argument(2),14));
  Layout.set_text_color(Guiyom.COLOR_BLACK);
  Layout.set_max_width(640);
  Started:=Ada.Real_Time.Clock;
  declare E : constant Guiyom.Text_Layout.Extents:=Layout.get_extents;
  begin Check(E.width>0 and then E.height>0); end;
  Compute_T(I):=Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Started);
  After_Count(I):=Guiyom.Text_Layout.Skia.Tester.cached_attempts(Owner);
  if Pin and then I mod 1024=0 then Layout.retain_paragraph_resource(Retained); end if;
  Started:=Ada.Real_Time.Clock;
  Okay(Factory.destroy_layout(Layout));
  Destroy_T(I):=Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Started);
  if Pin and then I>1 and then I mod 1024=1 then
   Started:=Ada.Real_Time.Clock;
   Guiyom.Render_Resources.clear(Retained);
   Release_T(I):=Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Started);
  end if;
  Check(After_Count(I)=((I-1) mod 1024)+1);
 end loop;
 Check(Guiyom.Text_Layout.Skia.Tester.get_reference_count(Owner)=1);
 Cleanup;
 for I in Values'Range loop
  Ada.Text_IO.Put_Line(Positive'Image(I)&","&Natural'Image(Before_Count(I))&","&
   Natural'Image(After_Count(I))&","&Duration'Image(Create_T(I))&","&
   Duration'Image(Compute_T(I))&","&Duration'Image(Destroy_T(I))&","&Duration'Image(Release_T(I)));
 end loop;
 Ada.Text_IO.Put_Line("CLEANUP,OK");
exception
 when Primary:others =>
  declare Saved:Ada.Exceptions.Exception_Occurrence;
  begin
   Ada.Exceptions.Save_Occurrence(Saved,Primary);
   if not Cleanup_Attempted then
    begin Cleanup;
    exception when Secondary:others =>
     Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,Ada.Exceptions.Exception_Information(Secondary));
    end;
   end if;
   Ada.Exceptions.Reraise_Occurrence(Saved);
  end;
end Cpu_Rotation_Probe;

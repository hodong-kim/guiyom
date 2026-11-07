-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- Explicit CPU component baseline; see tests/performance/README.md.
with Ada.Text_IO;
with Ada.Real_Time;
with Ada.Exceptions;
with Guiyom;
with Guiyom.Events;
with Guiyom.Session;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Widget;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
procedure Cpu_Window_Probe is
  use type Ada.Real_Time.Time;
  use type Guiyom.Widget.Widget_Access;
  Session : aliased Guiyom.Session.Context;
  Window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
  Initialized, Cleanup_Attempted : Boolean := False;
  type Counters is array(1 .. 16) of aliased Natural;
  Draws, Measures, Arranges : Counters := [others => 0];
  Children : array(1 .. 16) of Guiyom.Widget.Widget_Access := [others => null];
  Pending_Child : Guiyom.Widget.Widget_Access := null;
  Before : Counters;
  Started : Ada.Real_Time.Time;
  Elapsed : Duration;
  Resize_Event : aliased Guiyom.Events.Event :=
    (kind => Guiyom.Events.Window_Resize,
     resize => (observation =>
       (source_generation => 0, rejected_show_revision => 0,
            sequence => 1, display_scale_numerator => 1,
        display_scale_denominator => 1, text_scale_factor_numerator => 1,
        text_scale_factor_denominator => 1, logical_extent_available => True,
        logical_width => 1280, logical_height => 720,
        physical_extent_available => True, physical_width => 1280,
        physical_height => 720, presentation_available => True,
        applied_size_control_revision => 0)), others => <>);
  procedure Check(Value : Boolean; Message : String) is
  begin if not Value then raise Program_Error with Message; end if; end Check;
  procedure Cleanup is
  begin
    Check(not Cleanup_Attempted, "Cleanup retry"); Cleanup_Attempted := True;
    if Pending_Child /= null then
      if Pending_Child.get_parent = null then Guiyom.Widget.destroy(Pending_Child);
      else Pending_Child := null; end if;
    end if;
    if not Window.is_null then Guiyom.Widget.Window.destroy(Window); end if;
    if Initialized then
      Guiyom.Session.Reference_Runtime_Fixture.finalize(Session);
      Initialized := False;
    end if;
  end Cleanup;
begin
  Guiyom.Session.Reference_Runtime_Fixture.initialize(Session); Initialized := True;
  Window := Guiyom.Widget.Window.create
    (Session'unchecked_access, (1280,720), "CPU snapshot probe");
  for I in Children'Range loop
    Pending_Child := Guiyom.Widget.Tester.create_theme_activity_probe
      (null, Measures(I)'unchecked_access, Arranges(I)'unchecked_access, Draws(I)'unchecked_access, null);
    Pending_Child.set_visible(True);
    Window.add_child(Pending_Child);
    Children(I) := Pending_Child; Pending_Child := null;
  end loop;
  Window.set_visible(True);
  Guiyom.Widget.Window.Tester.set_realized_for_test(Window, True);
  Guiyom.Widget.Window.Tester.dispatch_event_for_test
    (Window, Guiyom.Events.Window_Resize, Resize_Event'access);
  for Attempt in 1 .. 64 loop
    Guiyom.Widget.Window.Tester.dispatch_visual_for_test(Window);
    exit when not Guiyom.Widget.Window.Tester.is_paint_pending(Window);
    delay 0.001;
  end loop;
  Check(not Guiyom.Widget.Window.Tester.is_paint_pending(Window), "Initial paint never settled");
  for I in Draws'Range loop Check(Draws(I)>0, "Initial child draw missing"); end loop;
  Before := Draws;
  Started := Ada.Real_Time.Clock;
  for I in 1 .. 100 loop
    Guiyom.Widget.Window.Tester.dispatch_visual_for_test(Window);
  end loop;
  Elapsed := Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Started);
  Check(Draws=Before, "Idle opportunities repainted");
  Ada.Text_IO.Put_Line("IDLE_OPPORTUNITIES,100,DRAW_DELTA,0,SECONDS," & Duration'Image(Elapsed));
  Before := Draws;
  for I in 1 .. 100 loop Children(1).repaint; end loop;
  Check(Guiyom.Widget.Window.Tester.is_paint_pending(Window), "Repaint was not pending");
  Started := Ada.Real_Time.Clock;
  Guiyom.Widget.Window.Tester.dispatch_visual_for_test(Window);
  Elapsed := Ada.Real_Time.To_Duration(Ada.Real_Time.Clock-Started);
  for I in Draws'Range loop
    Check(Draws(I)=Before(I)+1, "Coalesced paint must visit each visible child once");
  end loop;
  Ada.Text_IO.Put_Line("LOCAL_INVALIDATIONS,100,CHILDREN,16,DRAWS_PER_CHILD,1,SNAPSHOT_SECONDS," & Duration'Image(Elapsed));
  Ada.Text_IO.Put_Line("PENDING_AFTER_SNAPSHOT," &
    Boolean'Image(Guiyom.Widget.Window.Tester.is_paint_pending(Window)));
  Before := Draws;
  Guiyom.Widget.Window.Tester.dispatch_visual_for_test(Window);
  Check(Draws=Before, "Settled paint unexpectedly rebuilt");
  Cleanup;
  Ada.Text_IO.Put_Line("CLEANUP,OK");
exception
  when Primary : others =>
    declare Saved : Ada.Exceptions.Exception_Occurrence;
    begin
      Ada.Exceptions.Save_Occurrence(Saved,Primary);
      if not Cleanup_Attempted then
        begin Cleanup;
        exception when Secondary : others =>
          Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
            "CLEANUP_FAILURE," & Ada.Exceptions.Exception_Information(Secondary));
        end;
      end if;
      Ada.Exceptions.Reraise_Occurrence(Saved);
    end;
end Cpu_Window_Probe;

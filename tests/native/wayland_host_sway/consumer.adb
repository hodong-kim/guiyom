with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Text_IO;
with GNAT.OS_Lib;
with Sway_Host_Probe;
procedure Consumer is
  use type Sway_Host_Probe.Probe_Mode;
  mode : Sway_Host_Probe.Probe_Mode := Sway_Host_Probe.Capture_Cancel;
  expected_id : Natural := 0;
  procedure Initialize with Import, Convention => C, External_Name => "guiyom_init";
  procedure Finalize with Import, Convention => C, External_Name => "guiyom_finalize";
begin
  if Ada.Command_Line.Argument_Count not in 2 .. 4 then
    raise Constraint_Error with "Expected PRIVATE_WAYLAND_SOCKET ARTIFACT_DIRECTORY [capture-cancel|pointer-select|live-deactivate|compositor-loss|late-input|buffer-retirement]";
  end if;
  if Ada.Command_Line.Argument_Count >= 3 then
    if Ada.Command_Line.Argument (3) = "clipped-hit" then
      mode := Sway_Host_Probe.Clipped_Hit;
    elsif Ada.Command_Line.Argument (3) = "press-late" then
      mode := Sway_Host_Probe.Press_Late;
    elsif Ada.Command_Line.Argument (3) = "press-cancel" then
      mode := Sway_Host_Probe.Press_Cancel;
    elsif Ada.Command_Line.Argument (3) = "scroll-clipping" then
      mode := Sway_Host_Probe.Scroll_Clipping;
    elsif Ada.Command_Line.Argument (3) = "scroll-negative" then
      mode := Sway_Host_Probe.Scroll_Negative;
    elsif Ada.Command_Line.Argument (3) = "scroll-wheel" then
      mode := Sway_Host_Probe.Scroll_Wheel;
    elsif Ada.Command_Line.Argument (3) = "scroll-select" then
      mode := Sway_Host_Probe.Scroll_Select;
    elsif Ada.Command_Line.Argument (3) = "buffer-retirement" then
      mode := Sway_Host_Probe.Buffer_Retirement;
    elsif Ada.Command_Line.Argument (3) = "late-input" then
      mode := Sway_Host_Probe.Late_Input;
    elsif Ada.Command_Line.Argument (3) = "pointer-select" then
      mode := Sway_Host_Probe.Pointer_Select;
    elsif Ada.Command_Line.Argument (3) = "live-deactivate" then
      mode := Sway_Host_Probe.Live_Deactivate;
    elsif Ada.Command_Line.Argument (3) = "compositor-loss" then
      mode := Sway_Host_Probe.Compositor_Loss;
    elsif Ada.Command_Line.Argument (3) /= "capture-cancel" then
      raise Constraint_Error with "Unsupported Sway probe mode";
    end if;
  end if;
  if mode = Sway_Host_Probe.Scroll_Select then
    if Ada.Command_Line.Argument_Count /= 4 then
      raise Constraint_Error with "Scroll selection requires one bounded expected identity";
    end if;
    expected_id := Natural'Value (Ada.Command_Line.Argument (4));
    if expected_id not in 1 .. 256 then raise Constraint_Error; end if;
  elsif Ada.Command_Line.Argument_Count = 4 then
    raise Constraint_Error with "Unexpected identity argument";
  end if;
  Initialize;
  Sway_Host_Probe.run (Ada.Command_Line.Argument (1), Ada.Command_Line.Argument (2),
    mode, expected_id);
  Finalize;
exception
  when failure : others =>
    begin
      Ada.Text_IO.Put_Line ("FAIL sway host " & Ada.Exceptions.Exception_Information (failure));
      Ada.Text_IO.Flush;
    exception when others => null; end;
    GNAT.OS_Lib.OS_Exit (87);
end Consumer;

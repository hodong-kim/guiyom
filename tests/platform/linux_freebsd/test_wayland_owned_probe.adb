-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Text_IO;
with GNAT.OS_Lib;
with Guiyom.Display.Wayland.Owned_Tester;
procedure Test_Wayland_Owned_Probe is
begin
  if Ada.Command_Line.Argument_Count = 1 and then
     Ada.Command_Line.Argument(1) = "unknown"
  then
    Guiyom.Display.Wayland.Owned_Tester.run_unknown;
  elsif Ada.Command_Line.Argument_Count = 2 and then
        Ada.Command_Line.Argument(1) = "repeat"
  then
    Guiyom.Display.Wayland.Owned_Tester.run_regular
      (Positive'Value(Ada.Command_Line.Argument(2)));
  elsif Ada.Command_Line.Argument_Count = 1 and then
        Ada.Command_Line.Argument(1) = "surface"
  then
    Guiyom.Display.Wayland.Owned_Tester.run_surfaces;
  elsif Ada.Command_Line.Argument_Count = 2 and then
        Ada.Command_Line.Argument(1) = "surface-repeat"
  then
    Guiyom.Display.Wayland.Owned_Tester.run_surfaces
      (Positive'Value(Ada.Command_Line.Argument(2)));
  elsif Ada.Command_Line.Argument_Count = 0 then
    Guiyom.Display.Wayland.Owned_Tester.run_regular;
  else
    raise Program_Error with "Unknown owned proxy probe arguments";
  end if;
exception
  when failure : others =>
    Ada.Text_IO.Put_Line("FAIL owned-proxy: " & Ada.Exceptions.Exception_Information(failure));
    Ada.Text_IO.Flush;
    -- A failed ownership oracle may retain real Ada/native owners. Isolated
    -- failure is fail-stop, not a claim of successful in-process cleanup.
    GNAT.OS_Lib.OS_Exit(1);
end Test_Wayland_Owned_Probe;

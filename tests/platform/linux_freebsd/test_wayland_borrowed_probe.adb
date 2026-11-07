with Wayland_Host_Facade_Probe;
with Ada.Command_Line;
with Ada.Text_IO;
with Guiyom.Display.Wayland.Host_Tester;
procedure Test_Wayland_Borrowed_Probe is
begin
  if Ada.Command_Line.Argument_Count = 0 then
    Guiyom.Display.Wayland.Host_Tester.run_regular;
  elsif Ada.Command_Line.Argument_Count = 1 and then Ada.Command_Line.Argument(1)="facade" then
    Wayland_Host_Facade_Probe.run;
  elsif Ada.Command_Line.Argument_Count = 2 and then Ada.Command_Line.Argument(1)="facade-repeat" then
    Wayland_Host_Facade_Probe.run(Positive'Value(Ada.Command_Line.Argument(2)));
  elsif Ada.Command_Line.Argument_Count = 1 and then Ada.Command_Line.Argument(1)="qualification-menu" then
    Guiyom.Display.Wayland.Host_Tester.run_qualification_menu;
  elsif Ada.Command_Line.Argument_Count = 2 and then Ada.Command_Line.Argument(1)="qualification-menu-repeat" then
    Guiyom.Display.Wayland.Host_Tester.run_qualification_menu(Positive'Value(Ada.Command_Line.Argument(2)));
  elsif Ada.Command_Line.Argument_Count = 1 and then Ada.Command_Line.Argument(1)="qualification" then
    Guiyom.Display.Wayland.Host_Tester.run_qualification;
  elsif Ada.Command_Line.Argument_Count = 2 and then Ada.Command_Line.Argument(1)="qualification-repeat" then
    Guiyom.Display.Wayland.Host_Tester.run_qualification(Positive'Value(Ada.Command_Line.Argument(2)));
  elsif Ada.Command_Line.Argument_Count = 1 and then Ada.Command_Line.Argument(1)="scroll" then
    Guiyom.Display.Wayland.Host_Tester.run_scroll;
  elsif Ada.Command_Line.Argument_Count = 2 and then Ada.Command_Line.Argument(1)="scroll-repeat" then
    Guiyom.Display.Wayland.Host_Tester.run_scroll(Positive'Value(Ada.Command_Line.Argument(2)));
  elsif Ada.Command_Line.Argument_Count = 1 and then Ada.Command_Line.Argument(1)="control" then
    Guiyom.Display.Wayland.Host_Tester.run_control;
  elsif Ada.Command_Line.Argument_Count = 2 and then Ada.Command_Line.Argument(1)="control-repeat" then
    Guiyom.Display.Wayland.Host_Tester.run_control(Positive'Value(Ada.Command_Line.Argument(2)));
  elsif Ada.Command_Line.Argument_Count = 1 and then Ada.Command_Line.Argument(1)="output" then
    Guiyom.Display.Wayland.Host_Tester.run_output;
  elsif Ada.Command_Line.Argument_Count = 2 and then Ada.Command_Line.Argument(1)="output-repeat" then
    Guiyom.Display.Wayland.Host_Tester.run_output(Positive'Value(Ada.Command_Line.Argument(2)));
  elsif Ada.Command_Line.Argument_Count = 3 and then Ada.Command_Line.Argument(1) in "single-credit" | "single-credit-cancel" then
    Guiyom.Display.Wayland.Host_Tester.run_single_credit
      (Natural'Value(Ada.Command_Line.Argument(2)),Boolean'Value(Ada.Command_Line.Argument(3)),
       Ada.Command_Line.Argument(1)="single-credit-cancel");
  elsif Ada.Command_Line.Argument_Count = 1 and then Ada.Command_Line.Argument(1)="busy" then
    Guiyom.Display.Wayland.Host_Tester.run_busy;
  elsif Ada.Command_Line.Argument_Count = 2 and then Ada.Command_Line.Argument(1)="busy-repeat" then
    Guiyom.Display.Wayland.Host_Tester.run_busy(Positive'Value(Ada.Command_Line.Argument(2)));
  elsif Ada.Command_Line.Argument_Count = 1 and then Ada.Command_Line.Argument(1)="burst" then
    Guiyom.Display.Wayland.Host_Tester.run_burst;
  elsif Ada.Command_Line.Argument_Count = 2 and then Ada.Command_Line.Argument(1)="burst-repeat" then
    Guiyom.Display.Wayland.Host_Tester.run_burst(Positive'Value(Ada.Command_Line.Argument(2)));
  elsif Ada.Command_Line.Argument_Count = 1 and then Ada.Command_Line.Argument(1)="capacity" then
    Guiyom.Display.Wayland.Host_Tester.run_capacity;
  elsif Ada.Command_Line.Argument_Count = 2 and then Ada.Command_Line.Argument(1)="capacity-repeat" then
    Guiyom.Display.Wayland.Host_Tester.run_capacity(Positive'Value(Ada.Command_Line.Argument(2)));
  elsif Ada.Command_Line.Argument_Count = 1 and then Ada.Command_Line.Argument(1)="foreign" then
    Guiyom.Display.Wayland.Host_Tester.run_foreign;
  elsif Ada.Command_Line.Argument_Count = 2 and then Ada.Command_Line.Argument(1)="foreign-repeat" then
    Guiyom.Display.Wayland.Host_Tester.run_foreign(Positive'Value(Ada.Command_Line.Argument(2)));
  elsif Ada.Command_Line.Argument_Count = 1 and then Ada.Command_Line.Argument(1)="menu" then
    Guiyom.Display.Wayland.Host_Tester.run_menus;
  elsif Ada.Command_Line.Argument_Count = 2 and then Ada.Command_Line.Argument(1)="menu-repeat" then
    Guiyom.Display.Wayland.Host_Tester.run_menus(Positive'Value(Ada.Command_Line.Argument(2)));
  elsif Ada.Command_Line.Argument_Count = 1 and then Ada.Command_Line.Argument(1)="content" then
    Guiyom.Display.Wayland.Host_Tester.run_content;
  elsif Ada.Command_Line.Argument_Count = 1 and then Ada.Command_Line.Argument(1)="content-detach-unknown" then
    Guiyom.Display.Wayland.Host_Tester.run_content_detach_unknown;
  elsif Ada.Command_Line.Argument_Count = 2 and then Ada.Command_Line.Argument(1)="content-repeat" then
    Guiyom.Display.Wayland.Host_Tester.run_content(Positive'Value(Ada.Command_Line.Argument(2)));
  elsif Ada.Command_Line.Argument_Count = 2 and then
        Ada.Command_Line.Argument(1)="repeat"
  then
    declare
      count : constant Positive := Positive'Value(Ada.Command_Line.Argument(2));
    begin
      if count>10_000 then raise Program_Error with "Repeat bound exceeded";end if;
      Guiyom.Display.Wayland.Host_Tester.run_regular(count);
      Ada.Text_IO.Put_Line("PASS borrowed-host-repeat" & Positive'Image(count));
    end;
  elsif Ada.Command_Line.Argument_Count = 2 and then Ada.Command_Line.Argument(1)="role-shape-unknown" then
    Guiyom.Display.Wayland.Host_Tester.run_role_shape_unknown(Positive'Value(Ada.Command_Line.Argument(2)));
  elsif Ada.Command_Line.Argument_Count = 1 and then Ada.Command_Line.Argument(1)="role" then
    Guiyom.Display.Wayland.Host_Tester.run_roles;
  elsif Ada.Command_Line.Argument_Count = 2 and then Ada.Command_Line.Argument(1)="role-repeat" then
    Guiyom.Display.Wayland.Host_Tester.run_roles(Positive'Value(Ada.Command_Line.Argument(2)));
  elsif Ada.Command_Line.Argument_Count = 1 and then
    Ada.Command_Line.Argument(1) in "role-unknown" | "role-retire-unknown"
  then
    Guiyom.Display.Wayland.Host_Tester.run_role_unknown
      (Ada.Command_Line.Argument(1)="role-retire-unknown");
  elsif Ada.Command_Line.Argument_Count = 2 and then
        Ada.Command_Line.Argument(1)="target-repeat"
  then
    Guiyom.Display.Wayland.Host_Tester.run_targets
      (Positive'Value(Ada.Command_Line.Argument(2)));
  elsif Ada.Command_Line.Argument_Count = 1 and then
        Ada.Command_Line.Argument(1) in "target-return-unknown" | "target-return-unknown-throw"
  then
    Guiyom.Display.Wayland.Host_Tester.run_target_return_unknown
      (Ada.Command_Line.Argument(1)="target-return-unknown-throw");
  elsif Ada.Command_Line.Argument_Count = 1 and then
        Ada.Command_Line.Argument(1)="target"
  then
    Guiyom.Display.Wayland.Host_Tester.run_targets;
  elsif Ada.Command_Line.Argument_Count = 2 and then
        Ada.Command_Line.Argument(1)="target-unknown"
  then
    Guiyom.Display.Wayland.Host_Tester.run_target_unknown
      (Positive'Value(Ada.Command_Line.Argument(2)));
  elsif Ada.Command_Line.Argument_Count = 1 and then
        Ada.Command_Line.Argument(1)="slot-scan"
  then
    Guiyom.Display.Wayland.Host_Tester.run_slot_scan;
  elsif Ada.Command_Line.Argument_Count = 1 and then
        Ada.Command_Line.Argument(1) in "slot-unknown" | "slot-deferred-unknown"
  then
    Guiyom.Display.Wayland.Host_Tester.run_slot_unknown
      (Ada.Command_Line.Argument(1)="slot-deferred-unknown");
  elsif Ada.Command_Line.Argument_Count = 1 and then
        Ada.Command_Line.Argument(1) in "disposal-unknown" | "disposal-deferred-unknown"
  then
    Guiyom.Display.Wayland.Host_Tester.run_disposal_unknown
      (Ada.Command_Line.Argument(1)="disposal-deferred-unknown");
  elsif Ada.Command_Line.Argument_Count = 1 and then
        Ada.Command_Line.Argument(1) in "install-unknown" | "removal-unknown"
  then
    Guiyom.Display.Wayland.Host_Tester.run_unknown
      (Ada.Command_Line.Argument(1)="removal-unknown");
  else
    raise Program_Error with "Invalid borrowed host probe arguments";
  end if;
end Test_Wayland_Borrowed_Probe;

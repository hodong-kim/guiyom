-- Installed consumer: every explicit owner is scoped inside initialized SAL.
with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Text_IO;
with GNAT.OS_Lib;
with SDK_Ordinary_Probe;
procedure Consumer is
  procedure Initialize with Import, Convention => C, External_Name => "guiyom_init";
  procedure Finalize with Import, Convention => C, External_Name => "guiyom_finalize";
begin
  if Ada.Command_Line.Argument_Count/=1 or else
    Ada.Command_Line.Argument(1) not in "select" | "cancel"
  then raise Constraint_Error with "Expected select or cancel"; end if;
  Initialize;
  SDK_Ordinary_Probe.run(Ada.Command_Line.Argument(1)="select");
  Finalize;
  Ada.Text_IO.Put_Line("DONE"); Ada.Text_IO.Flush;
exception
  when failure : others =>
    begin
      Ada.Text_IO.Put_Line("FAIL installed ordinary SDK " & Ada.Exceptions.Exception_Information(failure));
      Ada.Text_IO.Flush;
    exception when others => null; end;
    -- Never guess cleanup safety after failed native/explicit ownership.
    GNAT.OS_Lib.OS_Exit(87);
end Consumer;

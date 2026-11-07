with Ada.Text_IO;
with Ada.Command_Line;
with Interfaces;
with Ada.Exceptions;
with GNAT.OS_Lib;
with Wayland_Host_Facade_Probe;
procedure Consumer is
  use type Interfaces.Unsigned_64;
  iterations : Positive := 1;
  aged : Boolean := False;
  progress_every : Natural := 0;
  rss_limit_bytes : Interfaces.Unsigned_64 := 0;
  procedure Initialize;
  pragma Import (C, Initialize, "guiyom_init");
  procedure Finalize;
  pragma Import (C, Finalize, "guiyom_finalize");
begin
  if Ada.Command_Line.Argument_Count=4 then
    if Ada.Command_Line.Argument(4)/="aged" then raise Constraint_Error; end if;
    aged:=True;
  end if;
  if Ada.Command_Line.Argument_Count in 3..4 then
    iterations := Positive'Value(Ada.Command_Line.Argument(1));
    progress_every := Positive'Value(Ada.Command_Line.Argument(2));
    rss_limit_bytes := Interfaces.Unsigned_64'Value(Ada.Command_Line.Argument(3));
    if iterations>50_000 or else progress_every>iterations or else rss_limit_bytes=0 then
      raise Constraint_Error with "Invalid bounded lifecycle qualification";
    end if;
  elsif Ada.Command_Line.Argument_Count/=0 then
    raise Constraint_Error with "Expected ITERATIONS PROGRESS_EVERY RSS_LIMIT_BYTES";
  end if;
  Initialize;
  -- Every explicit owner is scoped inside the initialized canonical SAL.
  if aged then
    Wayland_Host_Facade_Probe.run_aged(iterations,Positive(progress_every),rss_limit_bytes);
  else
    Wayland_Host_Facade_Probe.run(iterations,progress_every,rss_limit_bytes);
  end if;
  Finalize;
exception
  when Failure : others =>
    -- Failed native ownership is contained, never guessed safe to finalize.
    begin
      Ada.Text_IO.Put_Line("FAIL installed host SDK " &
        Ada.Exceptions.Exception_Information(Failure));
      Ada.Text_IO.Flush;
    exception when others => null; end;
    GNAT.OS_Lib.OS_Exit(87);
end Consumer;

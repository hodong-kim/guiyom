with Ada.Text_IO;
with Ada.Command_Line;
with Ada.Exceptions;
with Interfaces.C;
with GNAT.OS_Lib;
with Guiyom.Default_Runtime;
with Guiyom.Runtime;
procedure Consumer is
  use type Interfaces.C.int;
  use type Guiyom.Runtime.Status_Code;
  procedure Initialize with Import, Convention=>C, External_Name=>"guiyom_init";
  procedure Finalize with Import, Convention=>C, External_Name=>"guiyom_finalize";
  function Begin_Probe(failure_at : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention=>C, External_Name=>"owner_probe_begin";
  function End_Probe(label : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention=>C, External_Name=>"owner_probe_end";
  expected_oom : constant Guiyom.Runtime.Status_Code :=
    Guiyom.Runtime.Status_Code'Value(Ada.Command_Line.Argument(1));
  procedure Check(okay : Boolean; message : String) is
  begin
    if not okay then raise Program_Error with message; end if;
  end Check;
  procedure Complete_Owner is
    owner : Guiyom.Default_Runtime.Owner;
  begin
    Check(Guiyom.Default_Runtime.initialize(owner)=Guiyom.Runtime.OK,"Owner initialize");
    Check(Guiyom.Default_Runtime.finalize(owner)=Guiyom.Runtime.OK,"Owner finalize");
    Check(Guiyom.Default_Runtime.is_empty(owner),"Owner consumed");
  end Complete_Owner;
begin
  Check(Ada.Command_Line.Argument_Count=1 and then expected_oom/=Guiyom.Runtime.OK,
        "Expected pinned OUT_OF_MEMORY scalar");
  Initialize;
  Complete_Owner; -- Warm process/runtime/provider one-time facilities.
  Check(Begin_Probe(0)=0,"Begin balanced owner ledger");
  for iteration in 1..4 loop Complete_Owner; end loop;
  Check(End_Probe(0)=0,"Exact successful native lock ownership balance");
  for failure_at in 1..5 loop
    declare
      owner : Guiyom.Default_Runtime.Owner;
      status : Guiyom.Runtime.Status_Code;
    begin
      Check(Begin_Probe(Interfaces.C.int(failure_at))=0,"Begin allocation failure");
      status:=Guiyom.Default_Runtime.initialize(owner);
      Check(status=expected_oom,"Exact injected OUT_OF_MEMORY status");
      -- Root allocation failure is empty; later setup failure retains the
      -- already-owned implementation. The caller explicitly consumes it.
      if not Guiyom.Default_Runtime.is_empty(owner) then
        Check(Guiyom.Default_Runtime.finalize(owner)=Guiyom.Runtime.OK,
          "Retained failed owner explicitly finalized");
      end if;
      Check(Guiyom.Default_Runtime.is_empty(owner),"Failed owner consumed after cleanup");
      Check(End_Probe(Interfaces.C.int(failure_at))=0,"Partial native lock balance");
      Ada.Text_IO.Put_Line("OWNER_FAILURE STATUS" & status'Image);
      Check(Guiyom.Default_Runtime.initialize(owner)=Guiyom.Runtime.OK,"Reuse after OOM");
      Check(Guiyom.Default_Runtime.finalize(owner)=Guiyom.Runtime.OK,"Reuse finalize");
      Check(Guiyom.Default_Runtime.is_empty(owner),"Reuse consumed");
    end;
  end loop;
  Finalize;
  Ada.Text_IO.Put_Line("PASS owner-reclamation cases 6");
exception
  when failure : others =>
    Ada.Text_IO.Put_Line("FAIL owner-reclamation " & Ada.Exceptions.Exception_Information(failure));
    Ada.Text_IO.Flush;
    GNAT.OS_Lib.OS_Exit(87);
end Consumer;

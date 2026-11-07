with Ada.Command_Line;
with Ada.Text_IO;
with Ada.Exceptions;
with Interfaces.C;
with GNAT.OS_Lib;
with System;
with Guiyom.C.DRM_Callbacks;
pragma Elaborate_All (Guiyom.C.DRM_Callbacks);
with Guiyom.Widget;
with Guiyom.Widget.Expander;
with Guiyom.Widget.Button;
with Guiyom.Widget.Check_Box;
with Guiyom.Widget.Radio_Button;
with Guiyom.Widget.Switch;

procedure Native_Widget_Constructor_Storage is
  use type Interfaces.C.int;
  use type System.Address;
  use type Guiyom.Widget.Widget_Access;

  function Begin_Probe (a, m : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention => C, External_Name => "control_probe_begin";
  function Arm (a, m : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention => C, External_Name => "control_probe_arm";
  function Default_Checkpoint return Interfaces.C.int
    with Import, Convention => C, External_Name => "control_probe_default";
  function Baseline return Interfaces.C.int
    with Import, Convention => C, External_Name => "control_probe_baseline";
  function Resume_Capture return Interfaces.C.int
    with Import, Convention => C, External_Name => "control_probe_resume";
  function End_Probe (label : Interfaces.C.int) return Interfaces.C.int
    with Import, Convention => C, External_Name => "control_probe_end";

  procedure Check (okay : Boolean; message : String) is
  begin
    if not okay then raise Program_Error with message; end if;
  end Check;

  type Control_Kind is (Expander, Button, Check_Box, Radio_Grouped, Switch);
  selected : Control_Kind;
  function Kind_Name return String is
    (case selected is
       when Expander => "expander", when Button => "button",
       when Check_Box => "check-box", when Radio_Grouped => "radio-grouped",
       when Switch => "switch");

  item : Guiyom.Widget.Widget_Access := null;
  fault : Natural := 0;
  failed : Boolean := False;
  baseline_status, end_status : Interfaces.C.int;

  procedure Destroy_Once is
  begin
    -- A destructive failure must not be retried by an outer cleanup handler.
    Guiyom.Widget.destroy (item);
    Check (item = null, "Successful destruction consumes the owned Widget");
  exception
    when error : others =>
      Ada.Text_IO.Put_Line
        ("FAIL widget-constructor destruction uncertain: " &
         Ada.Exceptions.Exception_Information (error));
      Ada.Text_IO.Flush;
      GNAT.OS_Lib.OS_Exit (87);
  end Destroy_Once;
  procedure Construct_And_Destroy (census : Boolean := False) is
    procedure Seal_Census is
    begin
      if census then
        -- Radio census includes the fresh lexical Group and its first member,
        -- including vector/mutex setup. Other kinds count their constructor.
        Check (Arm (0, 0) = 0, "Seal successful construction-scope census");
        Check (Default_Checkpoint = 0, "Exact successful construction baseline");
      end if;
    end Seal_Census;
  begin
    if selected = Radio_Grouped then
      declare
        group : aliased Guiyom.Widget.Radio_Button.Group;
      begin
        item := Guiyom.Widget.Widget_Access
          (Guiyom.Widget.Radio_Button.create
             ("Constructor ownership probe", group'unchecked_access));
        Seal_Census;
        Destroy_Once;
      end;
      -- Group vector capacity and mutexes retire before outer Baseline/End.
      -- A failed constructor also unwinds this scope before the outer handler.
    else
      case selected is
        when Expander =>
          item := Guiyom.Widget.Widget_Access
            (Guiyom.Widget.Expander.create ("Constructor ownership probe"));
        when Button =>
          item := Guiyom.Widget.Widget_Access
            (Guiyom.Widget.Button.create ("Constructor ownership probe"));
        when Check_Box =>
          item := Guiyom.Widget.Widget_Access
            (Guiyom.Widget.Check_Box.create ("Constructor ownership probe"));
        when Switch =>
          item := Guiyom.Widget.Widget_Access
            (Guiyom.Widget.Switch.create ("Constructor ownership probe"));
        when Radio_Grouped =>
          raise Program_Error with "Grouped Radio requires its lexical owner";
      end case;
      Seal_Census;
      Destroy_Once;
    end if;
  end Construct_And_Destroy;

begin
  Check (Ada.Command_Line.Argument_Count in 3 .. 4 and then
    Ada.Command_Line.Argument (1) = "--kind", "Explicit control kind required");
  declare
    name : constant String := Ada.Command_Line.Argument (2);
  begin
    if name = "expander" then selected := Expander;
    elsif name = "button" then selected := Button;
    elsif name = "check-box" then selected := Check_Box;
    elsif name = "radio-grouped" then selected := Radio_Grouped;
    elsif name = "switch" then selected := Switch;
    else raise Program_Error with "Unknown constructor kind";
    end if;
  end;
  if Ada.Command_Line.Argument_Count = 3 and then
     Ada.Command_Line.Argument (3) = "--census"
  then
    null;
  elsif Ada.Command_Line.Argument_Count = 4 and then
        Ada.Command_Line.Argument (3) = "--allocation-failure"
  then
    fault := Natural'Value (Ada.Command_Line.Argument (4));
    Check (fault in 1 .. 8, "Allocation ordinal must fit the existing ledger");
  else
    raise Program_Error with
      "usage: native_widget_constructor_storage --kind KIND " &
      "--census | --allocation-failure 1..8";
  end if;

  Check (Guiyom.C.DRM_Callbacks.on_key'Address /= System.Null_Address,
    "Native callback semantic closure");
  -- Warm this exact full scope before capture; no Group storage escapes it.
  Construct_And_Destroy;
  Check (Begin_Probe (0, 0) = 0, "Begin existing fixed native ledger");

  if fault = 0 then
    Construct_And_Destroy (census => True);
    end_status := End_Probe (0);
    Check (end_status = 0, "Census final heap/native balance");
    Ada.Text_IO.Put_Line ("PASS widget-constructor-storage KIND " & Kind_Name & " census");
  else
    Check (Arm (Interfaces.C.int (fault), 0) = 0, "Arm empty baseline");
    Check (Default_Checkpoint = 0, "Exact empty baseline before constructor");
    begin
      Construct_And_Destroy;
    exception
      when Storage_Error => failed := True;
      when error : others =>
        -- Preserve the ledger even for an unexpected failure classification.
        end_status := End_Probe (Interfaces.C.int (fault));
        Ada.Text_IO.Put_Line ("WIDGET_CONSTRUCTOR_LEDGER_STATUS " & end_status'Image);
        Ada.Exceptions.Reraise_Occurrence (error);
    end;
    if not failed then
      end_status := End_Probe (Interfaces.C.int (fault));
      Ada.Text_IO.Put_Line ("WIDGET_CONSTRUCTOR_LEDGER_STATUS " & end_status'Image);
      raise Program_Error with "Selected allocation failure was not observed";
    end if;
    Check (item = null, "Failed constructor publishes no Widget");
    baseline_status := Baseline;
    if baseline_status /= 0 then
      -- End deactivates and reports survivors. Never retry uncertain cleanup.
      end_status := End_Probe (Interfaces.C.int (fault));
      Ada.Text_IO.Put_Line ("WIDGET_CONSTRUCTOR_LEDGER_STATUS " & end_status'Image);
      raise Program_Error with "Failed constructor did not restore empty baseline";
    end if;
    Check (Resume_Capture = 0, "Resume capture after exception handling");
    Construct_And_Destroy;
    end_status := End_Probe (Interfaces.C.int (fault));
    Check (end_status = 0, "Recovered constructor final heap/native balance");
    Ada.Text_IO.Put_Line ("PASS widget-constructor-storage KIND " & Kind_Name & " allocation" & fault'Image);
  end if;
exception
  when error : others =>
    Ada.Text_IO.Put_Line
      ("FAIL widget-constructor-storage " & Ada.Exceptions.Exception_Information (error));
    Ada.Text_IO.Flush;
    GNAT.OS_Lib.OS_Exit (87);
end Native_Widget_Constructor_Storage;

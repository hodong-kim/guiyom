-- ============================================================================
-- guiyom-display-command_execution.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Guiyom.Display_Commands;

package Guiyom.Display.Command_Execution is

  -- Executes one borrowed inert command on the exact Display authority.
  procedure execute
    (command : not null access constant Guiyom.Display_Commands.Command;
     context : in out Guiyom.Display.Context'class);

  -- Commits ownership release even when execution raises.  The first execution
  -- failure is returned as data after the acquired command has been consumed.
  procedure execute_and_release
    (command : in out Guiyom.Display_Commands.Command_Access;
     context : in out Guiyom.Display.Context'class;
     failed  : out Boolean;
     error   : out Ada.Exceptions.Exception_Occurrence);

end Guiyom.Display.Command_Execution;

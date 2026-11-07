-- ============================================================================
-- guiyom-display_commands-channel-window_control_tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Display_Commands.Channel.Window_Control_Tester is

  function staged_command_count (self : Producer) return Natural is
  begin
    if self.staging_token = 0 or else self.shared = null then
      return 0;
    end if;

    return self.shared.command_buffers(self.staging_token).count;
  end staged_command_count;

  procedure take_staged_command
    (self    : in out Producer;
     command : out Guiyom.Display_Commands.Command_Access;
     found   : out Boolean) is
  begin
    command := null;
    found   := False;

    if staged_command_count (self) = 0 then
      return;
    end if;

    declare
      buffer : Command_Buffer renames
        self.shared.command_buffers(self.staging_token);
    begin
      command := buffer.commands(1);

      if buffer.count > 1 then
        for i in 2 .. buffer.count loop
          buffer.commands(i - 1) := buffer.commands(i);
        end loop;
      end if;

      buffer.commands(buffer.count) := null;
      buffer.count                  := buffer.count - 1;
      found                         := command /= null;
    end;
  end take_staged_command;

end Guiyom.Display_Commands.Channel.Window_Control_Tester;

-- ============================================================================
-- guiyom-display_commands-channel-window_control_tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Display_Commands.Channel.Window_Control_Tester is

  -- Observes only the producer-owned unpublished staging buffer.
  function staged_command_count (self : Producer) return Natural;

  -- Transfers one staged command to the test without publishing or signaling.
  procedure take_staged_command
    (self    : in out Producer;
     command : out Guiyom.Display_Commands.Command_Access;
     found   : out Boolean);

end Guiyom.Display_Commands.Channel.Window_Control_Tester;

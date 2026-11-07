-- ============================================================================
-- guiyom-display-channel_binding.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Display.Channel_Binding is

  use type Guiyom.Display_Channels.Bundle_Access;

  procedure bind
    (self     : in out Guiyom.Display.Context'class;
     channels : not null Guiyom.Display_Channels.Bundle_Access;
      source_session : System.Address := System.Null_Address;
      source_generation : Interfaces.Unsigned_64 := 0) is
  begin
    if channels.control_consumer = null or else channels.event_queue = null then
      raise Program_Error with
        "Guiyom.Display.Channel_Binding: incomplete transport bundle";
    end if;

    if self.channels /= null then
      raise Program_Error with
        "Guiyom.Display.Channel_Binding: Display transport already bound";
    end if;

    self.anchor_source_session := source_session;
    self.anchor_source_generation := source_generation;
    self.channels := channels;
  end bind;

end Guiyom.Display.Channel_Binding;

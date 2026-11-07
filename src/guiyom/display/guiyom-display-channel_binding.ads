-- ============================================================================
-- guiyom-display-channel_binding.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display_Channels;

-- Internal construction seam. A Session binds one complete transport bundle
-- before backend startup; rebinding a live Display is forbidden.
package Guiyom.Display.Channel_Binding is

  procedure bind
    (self     : in out Guiyom.Display.Context'class;
     channels : not null Guiyom.Display_Channels.Bundle_Access;
      source_session : System.Address := System.Null_Address;
      source_generation : Interfaces.Unsigned_64 := 0);

end Guiyom.Display.Channel_Binding;

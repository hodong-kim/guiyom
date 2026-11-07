-- ============================================================================
-- guiyom-display-clipboard.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;
with Guiyom.Protocol.Clipboard;

package Guiyom.Display.Clipboard is

  -- Internal Session/Display Clipboard bridge.  This child is not an
  -- application API and owns no parallel Display or Session lifetime.
  procedure bind
    (self               : in out Guiyom.Display.Context'class;
     owner              : System.Address;
     take_work          : Guiyom.Protocol.Clipboard.Take_Work_Callback;
     publish_completion :
       Guiyom.Protocol.Clipboard.Publish_Completion_Callback;
     publish_changed    : Guiyom.Protocol.Clipboard.Publish_Changed_Callback);

  function get_capabilities (self : Guiyom.Display.Context'class)
  return Guiyom.Protocol.Clipboard.Capabilities;

  -- Requests a backend processing opportunity.  Notification is only a hint;
  -- pending work remains Session-owned until take_work transfers it.
  procedure request_processing (self : in out Guiyom.Display.Context'class);

  -- Called only from the concrete Display execution boundary.
  procedure process_pending (self : in out Guiyom.Display.Context'class);

  -- Concrete backends publish native observations through these helpers.  They
  -- never call application callbacks directly.
  procedure publish_text
    (self       : in out Guiyom.Display.Context'class;
     request_id : Guiyom.Protocol.Clipboard.Request_Id;
     text       : String);

  procedure publish_no_text
    (self       : in out Guiyom.Display.Context'class;
     request_id : Guiyom.Protocol.Clipboard.Request_Id);

  procedure publish_failure
    (self       : in out Guiyom.Display.Context'class;
     request_id : Guiyom.Protocol.Clipboard.Request_Id;
     result     : Guiyom.Protocol.Clipboard.Completion_Result);

  procedure publish_changed (self : in out Guiyom.Display.Context'class);

  function owned_text (self : Guiyom.Display.Context'class) return String;

end Guiyom.Display.Clipboard;

-- ============================================================================
-- guiyom-session-clipboard_bridge.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;
with Guiyom.Protocol.Clipboard;

package Guiyom.Session.Clipboard_Bridge is

  -- Repository-internal candidate service surface.  It is deliberately outside
  -- the supported Ada SDK until CLIP-D extracts the proven public API.
  function capabilities (self : in out Guiyom.Session.Context)
  return Guiyom.Protocol.Clipboard.Capabilities;

  procedure set_text
    (self   : in out Guiyom.Session.Context;
     text   : String;
     result : out Guiyom.Protocol.Clipboard.Submission_Result);

  procedure clear
    (self   : in out Guiyom.Session.Context;
     result : out Guiyom.Protocol.Clipboard.Submission_Result);

  procedure request_text
    (self      : in out Guiyom.Session.Context;
     callback  : Guiyom.Protocol.Clipboard.Text_Completion_Callback;
     user_data : System.Address;
     request   : out Guiyom.Protocol.Clipboard.Request_Id;
     result    : out Guiyom.Protocol.Clipboard.Submission_Result);

  function cancel_request
    (self    : in out Guiyom.Session.Context;
     request : Guiyom.Protocol.Clipboard.Request_Id) return Boolean;

  procedure set_changed_callback
    (self      : in out Guiyom.Session.Context;
     callback  : Guiyom.Protocol.Clipboard.Changed_Callback;
     user_data : System.Address;
     result    : out Guiyom.Protocol.Clipboard.Submission_Result);

  procedure clear_changed_callback (self : in out Guiyom.Session.Context);

end Guiyom.Session.Clipboard_Bridge;

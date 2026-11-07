-- ============================================================================
-- guiyom-session-clipboard_bridge.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Session.Clipboard_Bridge is

  function capabilities (self : in out Guiyom.Session.Context)
  return Guiyom.Protocol.Clipboard.Capabilities is
  begin
    return Guiyom.Session.clipboard_capabilities (self);
  end capabilities;

  procedure set_text
    (self   : in out Guiyom.Session.Context;
     text   : String;
     result : out Guiyom.Protocol.Clipboard.Submission_Result) is
  begin
    Guiyom.Session.clipboard_set_text (self, text, result);
  end set_text;

  procedure clear
    (self   : in out Guiyom.Session.Context;
     result : out Guiyom.Protocol.Clipboard.Submission_Result) is
  begin
    Guiyom.Session.clipboard_clear (self, result);
  end clear;

  procedure request_text
    (self      : in out Guiyom.Session.Context;
     callback  : Guiyom.Protocol.Clipboard.Text_Completion_Callback;
     user_data : System.Address;
     request   : out Guiyom.Protocol.Clipboard.Request_Id;
     result    : out Guiyom.Protocol.Clipboard.Submission_Result) is
  begin
    Guiyom.Session.clipboard_request_text
      (self, callback, user_data, request, result);
  end request_text;

  function cancel_request
    (self    : in out Guiyom.Session.Context;
     request : Guiyom.Protocol.Clipboard.Request_Id) return Boolean is
  begin
    return Guiyom.Session.clipboard_cancel_request (self, request);
  end cancel_request;

  procedure set_changed_callback
    (self      : in out Guiyom.Session.Context;
     callback  : Guiyom.Protocol.Clipboard.Changed_Callback;
     user_data : System.Address;
     result    : out Guiyom.Protocol.Clipboard.Submission_Result) is
  begin
    Guiyom.Session.clipboard_set_changed_callback
      (self, callback, user_data, result);
  end set_changed_callback;

  procedure clear_changed_callback (self : in out Guiyom.Session.Context) is
  begin
    Guiyom.Session.clipboard_clear_changed_callback (self);
  end clear_changed_callback;

end Guiyom.Session.Clipboard_Bridge;

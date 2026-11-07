-- ============================================================================
-- guiyom-clipboard.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Protocol.Clipboard;
with Guiyom.Session.Clipboard_Bridge;

package body Guiyom.Clipboard is

  use type Guiyom.Protocol.Clipboard.Request_Id;
  use type Interfaces.Unsigned_64;
  use type System.Address;

  procedure set_text
    (session : in out Guiyom.Session.Context;
     text    : String;
     result  : out Submission_Result) is
  begin
    Guiyom.Session.Clipboard_Bridge.set_text (session, text, result);
  end set_text;

  procedure clear
    (session : in out Guiyom.Session.Context;
     result  : out Submission_Result) is
  begin
    Guiyom.Session.Clipboard_Bridge.clear (session, result);
  end clear;

  procedure request_text
    (session   : in out Guiyom.Session.Context;
     callback  : Text_Completion_Callback;
     user_data : System.Address := System.NULL_ADDRESS;
     request   : out Request_Id;
     result    : out Submission_Result)
  is
    internal_request : Guiyom.Protocol.Clipboard.Request_Id :=
      Guiyom.Protocol.Clipboard.NO_REQUEST_ID;
  begin
    request := NO_REQUEST_ID;
    Guiyom.Session.Clipboard_Bridge.request_text
      (session, callback, user_data, internal_request, result);
    if result = Submission_Accepted then
      if internal_request = Guiyom.Protocol.Clipboard.NO_REQUEST_ID then
        raise Program_Error with
          "Guiyom.Clipboard: accepted read has no internal request identity";
      end if;
      request :=
        (owner    => session'address,
         sequence => Interfaces.Unsigned_64(internal_request));
    end if;
  end request_text;

  function cancel_request
    (session : in out Guiyom.Session.Context;
     request : Request_Id) return Boolean is
  begin
    if request.owner = System.NULL_ADDRESS or else
       request.owner /= session'address or else request.sequence = 0
    then
      return False;
    end if;

    return Guiyom.Session.Clipboard_Bridge.cancel_request
      (session, Guiyom.Protocol.Clipboard.Request_Id(request.sequence));
  end cancel_request;

  procedure set_changed_callback
    (session   : in out Guiyom.Session.Context;
     callback  : Changed_Callback;
     user_data : System.Address := System.NULL_ADDRESS;
     result    : out Submission_Result) is
  begin
    Guiyom.Session.Clipboard_Bridge.set_changed_callback
      (session, callback, user_data, result);
  end set_changed_callback;

  procedure clear_changed_callback
    (session : in out Guiyom.Session.Context) is
  begin
    Guiyom.Session.Clipboard_Bridge.clear_changed_callback (session);
  end clear_changed_callback;

end Guiyom.Clipboard;

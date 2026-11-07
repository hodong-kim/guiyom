-- ============================================================================
-- guiyom-protocol-clipboard.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Clipboard;
with Interfaces;
with System;

package Guiyom.Protocol.Clipboard is

  -- Internal bound for the first text-only Clipboard slice.  This is an
  -- implementation safety limit, not yet a public API contract.
  MAX_TEXT_BYTES : constant Positive := 16 * 1024 * 1024;

  type Request_Id is new Interfaces.Unsigned_64;
  NO_REQUEST_ID : constant Request_Id := 0;

  type Capabilities is record
    text_read            : Boolean := False;
    text_write           : Boolean := False;
    clear                : Boolean := False;
    change_notifications : Boolean := False;
    -- Backend-specific bound for text accepted into native ownership. Zero
    -- means no text-write capability. This remains an internal implementation
    -- contract until native backend evidence determines whether it belongs in
    -- the eventual public API.
    max_text_bytes       : Natural := 0;
  end record;

  NO_CAPABILITIES : constant Capabilities :=
    (text_read            => False,
     text_write           => False,
     clear                => False,
     change_notifications => False,
     max_text_bytes       => 0);

  subtype Submission_Result is Guiyom.Clipboard.Submission_Result;
  Submission_Accepted : constant Submission_Result :=
    Guiyom.Clipboard.Submission_Accepted;
  Submission_Busy : constant Submission_Result :=
    Guiyom.Clipboard.Submission_Busy;
  Submission_Unsupported : constant Submission_Result :=
    Guiyom.Clipboard.Submission_Unsupported;
  Submission_Closed : constant Submission_Result :=
    Guiyom.Clipboard.Submission_Closed;
  Submission_Invalid_Text : constant Submission_Result :=
    Guiyom.Clipboard.Submission_Invalid_Text;
  Submission_Resource_Limit : constant Submission_Result :=
    Guiyom.Clipboard.Submission_Resource_Limit;

  subtype Completion_Result is Guiyom.Clipboard.Completion_Result;
  Completion_Text : constant Completion_Result :=
    Guiyom.Clipboard.Completion_Text;
  Completion_No_Text : constant Completion_Result :=
    Guiyom.Clipboard.Completion_No_Text;
  Completion_Unsupported : constant Completion_Result :=
    Guiyom.Clipboard.Completion_Unsupported;
  Completion_Unavailable : constant Completion_Result :=
    Guiyom.Clipboard.Completion_Unavailable;
  Completion_External_Failure : constant Completion_Result :=
    Guiyom.Clipboard.Completion_External_Failure;
  Completion_Resource_Limit : constant Completion_Result :=
    Guiyom.Clipboard.Completion_Resource_Limit;
  Completion_Cancelled : constant Completion_Result :=
    Guiyom.Clipboard.Completion_Cancelled;

  subtype Text_Completion_Callback is Guiyom.Clipboard.Text_Completion_Callback;
  subtype Changed_Callback is Guiyom.Clipboard.Changed_Callback;

  type Text_Access is access all String;

  function is_text_size_supported (text : String) return Boolean;

  function is_valid_text (text : String) return Boolean;

  function copy_text (text : String) return Text_Access;

  procedure release_text (text : in out Text_Access);

  type Work_Kind is
    (No_Work,
     Set_Text_Work,
     Clear_Work,
     Request_Text_Work);

  type Work_Item is record
    kind       : Work_Kind := No_Work;
    id         : Request_Id := NO_REQUEST_ID;
    text       : Text_Access := null;
  end record;

  procedure clear (work : in out Work_Item);

  type Completion is record
    id         : Request_Id := NO_REQUEST_ID;
    result     : Completion_Result := Completion_External_Failure;
    text       : Text_Access := null;
  end record;

  procedure clear (item : in out Completion);

  -- These callbacks cross only the internal Session/Display handoff.  They are
  -- never application callbacks and never authorize native work by themselves.
  type Take_Work_Callback is access procedure
    (owner          : System.Address;
     source_display : System.Address;
     work           : out Work_Item;
     found          : out Boolean);

  type Publish_Completion_Callback is access procedure
    (owner          : System.Address;
     source_display : System.Address;
     item           : in out Completion);

  type Publish_Changed_Callback is access procedure
    (owner          : System.Address;
     source_display : System.Address);

end Guiyom.Protocol.Clipboard;
